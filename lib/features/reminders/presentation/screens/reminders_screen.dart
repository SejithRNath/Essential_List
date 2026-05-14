import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../providers/reminder_provider.dart';
import '../../../inventory/providers/inventory_provider.dart';
import '../../../inventory/data/models/inventory_item.dart';

class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remindersAsync = ref.watch(reminderProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Reminders'),
        actions: [
          if (remindersAsync.hasValue && remindersAsync.value!.isNotEmpty)
            IconButton(
              tooltip: 'Clear all reminders',
              icon: const Icon(Icons.clear_all),
              onPressed: () async {
                await ref.read(reminderProvider.notifier).clearAllReminders();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('All reminders cleared')),
                  );
                }
              },
            ),
        ],
      ),
      body: remindersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
        data: (reminders) => reminders.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle_outline, size: 64, color: Colors.grey.shade300),
                    const SizedBox(height: 16),
                    Text(
                      'No upcoming restocks',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: Colors.grey.shade500,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'We will let you know when items run low.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: reminders.length,
                itemBuilder: (context, index) {
                  final reminder = reminders[index];
                  final daysLeft = reminder.estimatedRunOutDate.difference(DateTime.now()).inDays;
                    final urgencyLabel = daysLeft <= 3
                      ? 'Needs attention'
                      : daysLeft <= 7
                        ? 'Running low soon'
                        : 'Forecasted restock';

                  // Color coding based on urgency
                  Color urgencyColor = Colors.grey.shade600;
                  if (daysLeft <= 3) {
                    urgencyColor = Theme.of(context).colorScheme.error;
                  } else if (daysLeft <= 7) {
                    urgencyColor = Theme.of(context).colorScheme.primary;
                  }

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.auto_awesome, size: 20, color: Theme.of(context).colorScheme.primary),
                              const SizedBox(width: 8),
                              Text(
                                urgencyLabel,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context).colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Estimated use: ${reminder.estimatedQuantity} of ${reminder.itemName}.',
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Estimated to run out in ${daysLeft > 0 ? "$daysLeft days" : "soon"} (${DateFormat("MMM d").format(reminder.estimatedRunOutDate)}).',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: urgencyColor,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () {
                                  ref.read(reminderProvider.notifier).snoozeReminder(reminder.id, const Duration(days: 7));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Reminded snoozed for 1 week')),
                                  );
                                },
                                child: const Text('Snooze'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () {
                                  ref.read(reminderProvider.notifier).dismissReminder(reminder.id);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Reminder cleared')),
                                  );
                                },
                                child: const Text('Clear'),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: () {
                                  final newItem = InventoryItem(
                                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                                    name: reminder.itemName,
                                    quantity: reminder.estimatedQuantity,
                                    addedBy: 'Smart Reminder',
                                    addedAt: DateTime.now(),
                                  );
                                  ref.read(inventoryProvider.notifier).addItem(newItem);
                                  ref.read(reminderProvider.notifier).dismissReminder(reminder.id);

                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Added ${reminder.itemName} to Out of Stock')),
                                  );
                                },
                                child: const Text('Add to Stock'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
