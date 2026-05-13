import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'core/theme/app_theme.dart';
import 'shared/widgets/main_navigation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint("Handling a background message: \${message.messageId}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Load environment variables
  await dotenv.load(fileName: ".env");
  
  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    
    final firestore = FirebaseFirestore.instance;
    
    // Enable offline persistence BEFORE making any queries
    await firestore.disableNetwork(); // Disable network first
    await firestore.enableNetwork();  // Then re-enable to ensure clean state
    
    firestore.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      sslEnabled: true,
    );
    
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    
    // Request FCM permissions
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    
    debugPrint("✓ Firebase initialized successfully");
  } catch (e) {
    debugPrint("✗ Firebase initialization error: $e");
  }

  runApp(
    const ProviderScope(
      child: EssentialListApp(),
    ),
  );
}

class EssentialListApp extends StatelessWidget {
  const EssentialListApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EssentialList',
      theme: AppTheme.lightTheme,
      // Temporarily hiding debug banner for cleaner UI presentation
      debugShowCheckedModeBanner: false,
      home: const MainNavigation(),
    );
  }
}
