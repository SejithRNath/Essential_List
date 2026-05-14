import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../inventory/data/models/inventory_item.dart';
import '../../../family/providers/family_space_provider.dart';
import '../../providers/auth_provider.dart';

class FamilyScreen extends ConsumerStatefulWidget {
  const FamilyScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends ConsumerState<FamilyScreen> {
  final TextEditingController _familyItemController = TextEditingController();
  final TextEditingController _joinCodeController = TextEditingController();

  @override
  void dispose() {
    _familyItemController.dispose();
    _joinCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final familySpaceAsync = ref.watch(familySpaceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Family Sync'),
        actions: [
          if (familySpaceAsync.hasValue && familySpaceAsync.value!.isNotEmpty)
            IconButton(
              tooltip: 'Clear family space',
              icon: const Icon(Icons.clear_all),
              onPressed: () async {
                await ref.read(familySpaceProvider.notifier).clearAllItems();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Family space cleared')),
                  );
                }
              },
            ),
        ],
      ),
      body: authState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : authState.user == null
              ? _buildSignIn(ref)
              : _buildFamilyInfo(context, ref, authState, familySpaceAsync),
    );
  }

  Widget _buildSignIn(WidgetRef ref) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.cloud_sync, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          const Text(
            'Sync lists with your family',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => ref.read(authProvider.notifier).signInAnonymously(),
            child: const Text('Enable Sync'),
          ),
        ],
      ),
    );
  }

  Widget _buildFamilyInfo(
    BuildContext context,
    WidgetRef ref,
    AuthState authState,
    AsyncValue<List<InventoryItem>> familySpaceAsync,
  ) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  children: [
                    const Text('Your Family Code', style: TextStyle(color: Colors.grey)),
                    const SizedBox(height: 8),
                    Text(
                      authState.familyId ?? 'Loading...',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 4,
                          ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Share this code with your family members so they can join your list.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Common Family Space',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Push items here and they will appear for everyone in your family code.',
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _familyItemController,
                      decoration: const InputDecoration(
                        hintText: 'e.g. Rice 2kg',
                        border: OutlineInputBorder(),
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _pushToFamilySpace(context, ref, authState),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => _pushToFamilySpace(context, ref, authState),
                      icon: const Icon(Icons.send),
                      label: const Text('Push to Family Space'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text('Family Space', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            familySpaceAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Text('Error: $err'),
              data: (items) => items.isEmpty
                  ? const Text('No shared items yet. Push items from Stock or Shop.')
                  : ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                              item.quantity != null && item.quantity!.isNotEmpty
                                  ? '${item.name} (${item.quantity})'
                                  : item.name,
                            ),
                            subtitle: Text('Shared by ${item.addedBy}'),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: 'Remove from Family Space',
                              onPressed: () async {
                                await ref.read(familySpaceProvider.notifier).removeItem(item.id);
                              },
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 24),
            const Text('Join Existing Family', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _joinCodeController,
                    decoration: const InputDecoration(
                      hintText: 'Enter 6-digit code',
                      border: OutlineInputBorder(),
                    ),
                    maxLength: 6,
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton(
                  onPressed: () {
                    final code = _joinCodeController.text.trim();
                    if (code.isNotEmpty) {
                      ref.read(authProvider.notifier).joinFamily(code);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Joined family: $code')),
                      );
                    }
                  },
                  child: const Text('Join'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            TextButton.icon(
              onPressed: () => ref.read(authProvider.notifier).signOut(),
              icon: const Icon(Icons.logout, color: Colors.red),
              label: const Text('Disable Sync (Sign Out)', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      ),
    );
  }

  void _pushToFamilySpace(BuildContext context, WidgetRef ref, AuthState authState) {
    final text = _familyItemController.text.trim();
    if (text.isEmpty) {
      return;
    }

    final parts = text.split(RegExp(r'\s+'));
    final quantityPattern = RegExp(r'^(\d+(?:\.\d+)?)\s*([a-zA-Z]+)?$');
    String itemName = text;
    String? quantity;

    if (parts.length > 1) {
      final lastToken = parts.last;
      final match = quantityPattern.firstMatch(lastToken);
      if (match != null) {
        quantity = match.group(0);
        itemName = parts.sublist(0, parts.length - 1).join(' ');
      }
    }

    final newItem = InventoryItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: itemName,
      quantity: quantity,
      addedBy: 'Family Member',
      addedAt: DateTime.now(),
    );

    ref.read(familySpaceProvider.notifier).addItem(newItem);
    _familyItemController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Pushed $itemName to family space')),
    );
  }
}
