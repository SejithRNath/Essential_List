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

DateTime estimateRunOutDateFromQuantity(String itemName, String? quantity) {
  final normalizedQuantity = quantity?.trim().toLowerCase();

  // Only call this function for staple items (rice, flour, sugar, oil, etc.).
  // If no quantity provided, assume a default conservative period for staples.
  final match = RegExp(r'^(\d+(?:\.\d+)?)\s*([a-zA-Z]+)?\b').firstMatch(normalizedQuantity ?? '');
  final amount = match != null ? double.tryParse(match.group(1) ?? '') : null;
  final unit = match?.group(2) ?? '';

  // Default days for a single unit when quantity is unspecified
  var days = 30;

  if (amount != null) {
    // Normalize unit
    final u = unit.toLowerCase();

    if (u.startsWith('kg') || u == 'kilo' || u == 'kilos') {
      // For staples like rice/beans/flour: 1 kg ≈ 30 days
      days = (amount * 30).round();
    } else if (u == 'g' || u == 'gram' || u == 'grams') {
      // grams -> convert to kg proportionally
      days = ((amount / 1000.0) * 30).round().clamp(3, 365);
    } else if (u.startsWith('l') || u == 'liter' || u == 'liters' || u == 'litre' || u == 'litres') {
      // Liquids: oil, milk (but perishables should be excluded earlier)
      // 1 L of oil ~ 60 days use for a household
      days = (amount * 60).round();
    } else if (['pcs', 'piece', 'pieces', 'pack', 'packs', 'bottle', 'bottles', 'cup', 'cups'].contains(u)) {
      days = (amount * 14).round();
    } else {
      // Unknown unit: make a moderate estimate
      days = (amount * 30).round();
    }
  }

  // Clamp to sensible bounds
  days = days.clamp(3, 365);

  // Slight adjustments for high-turnover perishables were handled by caller
  return DateTime.now().add(Duration(days: days));
}

/// Returns true if the given item name should receive an automatic "smart" reminder.
bool shouldCreateSmartReminder(String itemName) {
  final name = itemName.toLowerCase();

  // Staple keywords that are meaningful for periodic restock reminders
  const staples = [
    'rice',
    'flour',
    'sugar',
    'oil',
    'beans',
    'lentil',
    'pasta',
    'coffee',
    'tea',
    'salt',
    'cereal',
    'toilet paper',
    'detergent',
  ];

  for (final s in staples) {
    if (name.contains(s)) return true;
  }

  return false;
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

  Future<void> clearAllReminders() async {
    final familyId = ref.read(authProvider).familyId;
    if (familyId != null) {
      final snapshot = await _firestore
          .collection('families')
          .doc(familyId)
          .collection('reminders')
          .get();

      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }
}

final reminderProvider = StreamNotifierProvider.autoDispose<ReminderNotifier, List<ReminderItem>>(() {
  return ReminderNotifier();
});
