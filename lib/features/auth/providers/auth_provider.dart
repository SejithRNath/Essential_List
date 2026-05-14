import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'dart:async';

class AuthState {
  final firebase_auth.User? user;
  final String? familyId;
  final bool isLoading;

  AuthState({this.user, this.familyId, this.isLoading = true});

  AuthState copyWith({
    firebase_auth.User? user,
    String? familyId,
    bool? isLoading,
  }) {
    return AuthState(
      user: user ?? this.user,
      familyId: familyId ?? this.familyId,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class AuthNotifier extends Notifier<AuthState> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  AuthState build() {
    _init();
    return AuthState(isLoading: true);
  }

  Future<void> _init() async {
    _auth.authStateChanges().listen((user) async {
      if (user != null) {
        try {
          // Try to fetch user doc with timeout to avoid hanging on offline state
          final doc = await _firestore
              .collection('users')
              .doc(user.uid)
              .get(const GetOptions(source: Source.serverAndCache))
              .timeout(
                const Duration(seconds: 5),
                onTimeout: () {
                  // If offline/timeout, create an empty snapshot to use cache/defaults
                  print("⚠️ Timeout fetching user doc (likely offline). Using local cache...");
                  throw TimeoutException('Firestore fetch timed out', Duration.zero);
                },
              );
          
          String? familyId;
          if (doc.exists) {
            familyId = doc.data()?['familyId'];
          } else {
            // New user, create with generated family ID
            familyId = _generateFamilyCode();
            try {
              await _firestore.collection('users').doc(user.uid).set({
                'familyId': familyId,
                'createdAt': FieldValue.serverTimestamp(),
              });
            } catch (e) {
              print("⚠️ Could not save user doc (offline): $e");
              // Continue anyway - will save when connection restored
            }
          }
          
          state = AuthState(user: user, familyId: familyId, isLoading: false);
        } on TimeoutException {
          // Offline or slow connection - use placeholder family ID for now
          print("⚠️ Auth init offline - using temporary family ID");
          state = AuthState(
            user: user, 
            familyId: 'temp_${user.uid.substring(0, 8)}',
            isLoading: false,
          );
        } catch (e) {
          print("✗ Error accessing Firestore during init: $e");
          // Fallback: use temporary family ID based on user
          state = AuthState(
            user: user, 
            familyId: 'temp_${user.uid.substring(0, 8)}',
            isLoading: false,
          );
        }
      } else {
        state = AuthState(user: null, familyId: null, isLoading: false);
        // Automatically sign in anonymously so the app works out of the box
        signInAnonymously();
      }
    });
  }

  Future<void> signInAnonymously() async {
    try {
      state = state.copyWith(isLoading: true);
      await _auth.signInAnonymously();
    } catch (e) {
      state = state.copyWith(isLoading: false);
      print("Error signing in anonymously: $e");
    }
  }

  Future<void> joinFamily(String newFamilyId) async {
    final user = state.user;
    final normalizedFamilyId = newFamilyId.trim();
    if (user != null && normalizedFamilyId.isNotEmpty) {
      state = state.copyWith(isLoading: true);
      try {
        await _firestore.collection('users').doc(user.uid).set({
          'familyId': normalizedFamilyId,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        await _firestore.collection('families').doc(normalizedFamilyId).set({
          'familyId': normalizedFamilyId,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        state = state.copyWith(familyId: normalizedFamilyId, isLoading: false);
      } catch (e) {
        state = state.copyWith(isLoading: false);
        print("Error joining family: $e");
      }
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  String _generateFamilyCode() {
    // Generate a simple 6-character random alphanumeric code
    final now = DateTime.now().millisecondsSinceEpoch.toString();
    return now.substring(now.length - 6);
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(() {
  return AuthNotifier();
});
