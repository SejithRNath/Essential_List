import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/models/inventory_item.dart';

class InventoryNotifier extends StreamNotifier<List<InventoryItem>> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Stream<List<InventoryItem>> build() {
    final authState = ref.watch(authProvider);
    final familyId = authState.familyId;
    
    // Don't try to query if familyId is not available
    if (familyId == null || familyId.isEmpty) {
      return Stream.value([]);
    }

    try {
      // Use serverAndCache source to work offline + online
      // This allows Firestore to serve cached data if offline
      return _firestore
          .collection('families')
          .doc(familyId)
          .collection('inventory')
          .orderBy('addedAt', descending: true)
          .snapshots(includeMetadataChanges: true)
          .handleError(
            (error) {
              debugPrint("❌ Inventory stream error: $error");
              // Return empty list on error to prevent crashes
              return <InventoryItem>[];
            },
          )
          .map((snapshot) {
            try {
              return snapshot.docs
                  .map((doc) => InventoryItem.fromJson(doc.data(), doc.id))
                  .toList();
            } catch (e) {
              debugPrint("❌ Error parsing inventory items: $e");
              return [];
            }
          });
    } catch (e) {
      debugPrint("❌ Error setting up inventory stream: $e");
      return Stream.value([]);
    }
  }

  Future<void> addItem(InventoryItem item) async {
    final familyId = ref.read(authProvider).familyId;
    if (familyId != null && familyId.isNotEmpty) {
      try {
        await _firestore
            .collection('families')
            .doc(familyId)
            .collection('inventory')
            .doc(item.id)
            .set(item.toJson());
        debugPrint("✓ Item added: ${item.name}");
      } catch (e) {
        debugPrint("❌ Error adding item: $e");
        rethrow;
      }
    } else {
      debugPrint("⚠️ Cannot add item: familyId is null. User might not be signed in.");
      throw StateError('Family ID not available');
    }
  }

  Future<void> toggleShopping(String id, bool currentStatus) async {
    final familyId = ref.read(authProvider).familyId;
    if (familyId != null && familyId.isNotEmpty) {
      try {
        await _firestore
            .collection('families')
            .doc(familyId)
            .collection('inventory')
            .doc(id)
            .update({'isShopping': !currentStatus});
      } catch (e) {
        debugPrint("❌ Error toggling shopping status: $e");
        rethrow;
      }
    }
  }

  Future<void> removeItem(String id) async {
    final familyId = ref.read(authProvider).familyId;
    if (familyId != null && familyId.isNotEmpty) {
      try {
        await _firestore
            .collection('families')
            .doc(familyId)
            .collection('inventory')
            .doc(id)
            .delete();
      } catch (e) {
        debugPrint("❌ Error removing item: $e");
        rethrow;
      }
    }
  }
}

final inventoryProvider = StreamNotifierProvider.autoDispose<InventoryNotifier, List<InventoryItem>>(() {
  return InventoryNotifier();
});

final outOfStockProvider = Provider.autoDispose<AsyncValue<List<InventoryItem>>>((ref) {
  final itemsAsync = ref.watch(inventoryProvider);
  return itemsAsync.whenData((items) => items.where((item) => !item.isShopping).toList());
});

final shoppingListProvider = Provider.autoDispose<AsyncValue<List<InventoryItem>>>((ref) {
  final itemsAsync = ref.watch(inventoryProvider);
  return itemsAsync.whenData((items) => items.where((item) => item.isShopping).toList());
});
