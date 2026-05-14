import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../../inventory/data/models/inventory_item.dart';

class FamilySpaceNotifier extends StreamNotifier<List<InventoryItem>> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Stream<List<InventoryItem>> build() {
    final familyId = ref.watch(authProvider).familyId;
    if (familyId == null || familyId.isEmpty) {
      return Stream.value([]);
    }

    return _firestore
        .collection('families')
        .doc(familyId)
        .collection('family_space')
        .orderBy('addedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => InventoryItem.fromJson(doc.data(), doc.id))
            .toList());
  }

  Future<void> addItem(InventoryItem item) async {
    final familyId = ref.read(authProvider).familyId;
    if (familyId == null || familyId.isEmpty) {
      throw StateError('Family ID not available');
    }

    await _firestore
        .collection('families')
        .doc(familyId)
        .collection('family_space')
        .doc(item.id)
        .set(item.toJson());
  }

  Future<void> addItems(Iterable<InventoryItem> items) async {
    final familyId = ref.read(authProvider).familyId;
    if (familyId == null || familyId.isEmpty) {
      throw StateError('Family ID not available');
    }

    final batch = _firestore.batch();
    final familySpace = _firestore.collection('families').doc(familyId).collection('family_space');
    for (final item in items) {
      batch.set(familySpace.doc(item.id), item.toJson(), SetOptions(merge: true));
    }
    await batch.commit();
  }

  Future<void> removeItem(String id) async {
    final familyId = ref.read(authProvider).familyId;
    if (familyId == null || familyId.isEmpty) {
      return;
    }

    await _firestore
        .collection('families')
        .doc(familyId)
        .collection('family_space')
        .doc(id)
        .delete();
  }

  Future<void> clearAllItems() async {
    final familyId = ref.read(authProvider).familyId;
    if (familyId == null || familyId.isEmpty) {
      return;
    }

    final snapshot = await _firestore
        .collection('families')
        .doc(familyId)
        .collection('family_space')
        .get();

    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}

final familySpaceProvider = StreamNotifierProvider.autoDispose<FamilySpaceNotifier, List<InventoryItem>>(() {
  return FamilySpaceNotifier();
});