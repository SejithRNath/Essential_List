import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/auth_provider.dart';

class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Family Sync'),
      ),
      body: authState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : authState.user == null
              ? _buildSignIn(ref)
              : _buildFamilyInfo(context, ref, authState),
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

  Widget _buildFamilyInfo(BuildContext context, WidgetRef ref, AuthState authState) {
    final joinCodeController = TextEditingController();

    return Padding(
      padding: const EdgeInsets.all(24.0),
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
          const Text('Join Existing Family', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: joinCodeController,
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
                  final code = joinCodeController.text.trim();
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
          const Spacer(),
          TextButton.icon(
            onPressed: () => ref.read(authProvider.notifier).signOut(),
            icon: const Icon(Icons.logout, color: Colors.red),
            label: const Text('Disable Sync (Sign Out)', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
