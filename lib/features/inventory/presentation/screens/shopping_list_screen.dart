import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/inventory_provider.dart';
import '../../../family/providers/family_space_provider.dart';
import '../../../reminders/providers/reminder_provider.dart';

class ShoppingListScreen extends ConsumerWidget {
  const ShoppingListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shoppingItemsAsync = ref.watch(shoppingListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shopping List'),
        actions: [
          if (shoppingItemsAsync.hasValue && shoppingItemsAsync.value!.isNotEmpty)
            IconButton(
              tooltip: 'Push all to family space',
              icon: const Icon(Icons.group_add_outlined),
              onPressed: () async {
                await ref.read(familySpaceProvider.notifier).addItems(
                      shoppingItemsAsync.value!,
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('All shopping items pushed to family space')),
                  );
                }
              },
            ),
          shoppingItemsAsync.maybeWhen(
            data: (shoppingItems) => shoppingItems.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_all),
                    tooltip: 'Clear All',
                    onPressed: () {
                      // Confirm clear
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Clear List?'),
                          content: const Text('Are you sure you want to clear all items from your shopping list?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () {
                                for (var item in shoppingItems) {
                                  ref.read(inventoryProvider.notifier).removeItem(item.id);
                                }
                                Navigator.pop(context);
                              },
                              child: const Text('Clear'),
                            ),
                          ],
                        ),
                      );
                    },
                  )
                : const SizedBox.shrink(),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: shoppingItemsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
        data: (items) => items.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.shopping_bag_outlined, size: 64, color: Colors.grey.shade300),
                    const SizedBox(height: 16),
                    Text(
                      'Your list is empty',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: Colors.grey.shade500,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Move items from Out of Stock to see them here.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: Theme.of(context).colorScheme.surface,
                    child: CheckboxListTile(
                      title: Text(
                        item.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      subtitle: item.quantity != null
                          ? Text(item.quantity!, style: Theme.of(context).textTheme.bodySmall)
                          : null,
                      value: false, // In a real app, we'd toggle a 'purchased' state before deleting
                      activeColor: Theme.of(context).colorScheme.primary,
                      onChanged: (bool? value) {
                        if (value == true) {
                          // Check off and remove
                          ref.read(inventoryProvider.notifier).removeItem(item.id);

                          // Only create a smart reminder for staple items
                          if (shouldCreateSmartReminder(item.name)) {
                            final newReminder = ReminderItem(
                              id: DateTime.now().millisecondsSinceEpoch.toString(),
                              itemName: item.name,
                              estimatedQuantity: item.quantity ?? '1',
                              estimatedRunOutDate: estimateRunOutDateFromQuantity(item.name, item.quantity),
                            );
                            ref.read(reminderProvider.notifier).addReminder(newReminder);
                          }

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${item.name} checked off!'),
                              duration: const Duration(seconds: 2),
                              action: SnackBarAction(
                                label: 'UNDO',
                                onPressed: () {
                                  ref.read(inventoryProvider.notifier).addItem(item);
                                },
                              ),
                            ),
                          );
                        }
                      },
                      secondary: IconButton(
                        icon: const Icon(Icons.more_horiz),
                        tooltip: 'More actions',
                        onPressed: () async {
                          final choice = await showModalBottomSheet<String>(
                            context: context,
                            builder: (sheetContext) => SafeArea(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ListTile(
                                    leading: const Icon(Icons.group_add_outlined),
                                    title: const Text('Push to Family Space'),
                                    onTap: () => Navigator.pop(sheetContext, 'family'),
                                  ),
                                  ListTile(
                                    leading: const Icon(Icons.remove_shopping_cart_outlined),
                                    title: const Text('Move back to Out of Stock'),
                                    onTap: () => Navigator.pop(sheetContext, 'back'),
                                  ),
                                ],
                              ),
                            ),
                          );

                          if (choice == 'family') {
                            await ref.read(familySpaceProvider.notifier).addItem(item);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Pushed ${item.name} to family space')),
                              );
                            }
                          } else if (choice == 'back') {
                            await ref.read(inventoryProvider.notifier).toggleShopping(item.id, true);
                          }
                        },
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
