import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../auth/providers/auth_provider.dart';

class ReminderItem {
  final String id;
  final String itemName;
  final String estimatedQuantity;
  final DateTime estimatedRunOutDate;

  ReminderItem({
    required this.id,
    required this.itemName,
    required this.estimatedQuantity,
    required this.estimatedRunOutDate,
  });

  Map<String, dynamic> toJson() {
    return {
      'itemName': itemName,
      'estimatedQuantity': estimatedQuantity,
      'estimatedRunOutDate': estimatedRunOutDate.toIso8601String(),
    };
  }

  factory ReminderItem.fromJson(Map<String, dynamic> json, String id) {
    return ReminderItem(
      id: id,
      itemName: json['itemName'] as String,
      estimatedQuantity: json['estimatedQuantity'] as String,
      estimatedRunOutDate: DateTime.parse(json['estimatedRunOutDate'] as String),
    );
  }
}

class ReminderNotifier extends StreamNotifier<List<ReminderItem>> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Stream<List<ReminderItem>> build() {
    final familyId = ref.watch(authProvider).familyId;
    if (familyId == null) {
      return Stream.value([]);
    }

    return _firestore
        .collection('families')
        .doc(familyId)
        .collection('reminders')
        .orderBy('estimatedRunOutDate')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ReminderItem.fromJson(doc.data(), doc.id))
            .toList());
  }

  Future<void> addReminder(ReminderItem item) async {
    final familyId = ref.read(authProvider).familyId;
    if (familyId != null) {
      await _firestore
          .collection('families')
          .doc(familyId)
          .collection('reminders')
          .doc(item.id)
          .set(item.toJson());
    }
  }

  Future<void> snoozeReminder(String id, Duration duration) async {
    final familyId = ref.read(authProvider).familyId;
    if (familyId != null) {
      final docRef = _firestore
          .collection('families')
          .doc(familyId)
          .collection('reminders')
          .doc(id);
      
      final doc = await docRef.get();
      if (doc.exists) {
        final currentRunOutDate = DateTime.parse(doc.data()!['estimatedRunOutDate'] as String);
        await docRef.update({
          'estimatedRunOutDate': currentRunOutDate.add(duration).toIso8601String(),
        });
      }
    }
  }

  Future<void> dismissReminder(String id) async {
    final familyId = ref.read(authProvider).familyId;
    if (familyId != null) {
      await _firestore
          .collection('families')
          .doc(familyId)
          .collection('reminders')
          .doc(id)
          .delete();
    }
  }
}

final reminderProvider = StreamNotifierProvider.autoDispose<ReminderNotifier, List<ReminderItem>>(() {
  return ReminderNotifier();
});
