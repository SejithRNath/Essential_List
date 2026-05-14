import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/voice_service.dart';
import '../../../family/providers/family_space_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../data/models/inventory_item.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  bool _isListening = false;
  bool _isProcessing = false;
  String _listeningText = "Listening...";
  String _processingStatus = ""; // New: for granular feedback
  bool _showError = false;
  String _errorMessage = "";
  bool _canManualAdd = false;
  final TextEditingController _textController = TextEditingController();
  bool _isTyping = false;
  DateTime? _recordingStartedAt;

  late AnimationController _micAnimController;

  @override
  void initState() {
    super.initState();
    _micAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _textController.addListener(() {
      setState(() {
        _isTyping = _textController.text.trim().isNotEmpty;
      });
    });
  }

  @override
  void dispose() {
    _micAnimController.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _showTabNotice(
    String message, {
    Color? color,
    IconData icon = Icons.info_outline,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        duration: duration,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.only(left: 16, right: 16, bottom: 92),
        backgroundColor: color ?? Theme.of(context).colorScheme.primary,
        content: Row(
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitManualEntry() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _isProcessing = true;
      _processingStatus = "Processing text...";
      _showError = false;
      _isTyping = false;
    });

    final voiceService = ref.read(voiceServiceProvider);

    // Unfocus keyboard
    FocusScope.of(context).unfocus();

    final extracted = await voiceService.extractItemFromText(
      text,
      onStatusChange: (status) {
        if (mounted) {
          setState(() {
            _processingStatus = status;
          });
        }
      },
    );

    if (extracted != null && mounted) {
      _textController.clear();
      _showConfirmationSheet(extracted);
    } else {
      if (mounted) {
        setState(() {
          _showError = true;
          _errorMessage = "Could not parse text. Try again.";
          _isProcessing = false;
          _isTyping = _textController.text.isNotEmpty;
        });
      }
    }
  }

  Future<void> _startRecording() async {
    final voiceService = ref.read(voiceServiceProvider);

    setState(() {
      _isListening = true;
      _listeningText = "Listening...";
      _showError = false;
      _processingStatus = "";
      _recordingStartedAt = DateTime.now();
    });

    debugPrint("=== START: Voice input handler ===");

    try {
      await voiceService.startListening((text) {
        if (mounted) {
          setState(() {
            _listeningText = text;
          });
        }
      });
    } catch (e) {
      debugPrint("=== Voice input ERROR: $e ===");
      final isSttUnavailable =
          e is StateError &&
          e.toString().toLowerCase().contains('speech-to-text');
      if (mounted) {
        setState(() {
          _isListening = false;
          _isProcessing = false;
          _showError = true;
          _errorMessage = isSttUnavailable
              ? 'Speech-to-text not available on this device.'
              : 'Error: ${e.toString()}';
          _canManualAdd = isSttUnavailable;
        });
      }
    }
  }

  Future<void> _stopRecordingAndProcess() async {
    if (!_isListening) return;

    final voiceService = ref.read(voiceServiceProvider);
    await voiceService.stopListening();

    final startedAt = _recordingStartedAt;
    final heldFor = startedAt == null ? Duration.zero : DateTime.now().difference(startedAt);

    if (heldFor < const Duration(milliseconds: 350)) {
      if (mounted) {
        setState(() {
          _isListening = false;
          _isProcessing = false;
          _processingStatus = "";
          _recordingStartedAt = null;
        });
      }
      return;
    }

    setState(() {
      _isListening = false;
      _isProcessing = true;
      _processingStatus = "Processing speech...";
      _recordingStartedAt = null;
    });

    final finalText = _listeningText;
    if (finalText == "Listening..." || finalText.trim().isEmpty) {
      setState(() {
        _isProcessing = false;
        _showError = false;
      });
      return;
    }

    final extracted = await voiceService.extractItemFromText(
      finalText,
      onStatusChange: (status) {
        if (mounted) {
          setState(() {
            _processingStatus = status;
          });
        }
      },
    );

    if (extracted != null && mounted) {
      _showConfirmationSheet(extracted);
    } else {
      if (mounted) {
        setState(() {
          _showError = true;
          _errorMessage = "Could not understand the voice input. Try again.";
          _isProcessing = false;
        });
      }
    }
  }

  void _showConfirmationSheet(ExtractedItem extracted) {
    setState(() {
      _isProcessing = false;
    });

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 24,
            right: 24,
            top: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Confirm Item',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Text(
                'Name: ${extracted.name}',
                style: const TextStyle(fontSize: 16),
              ),
              if (extracted.quantity != null)
                Text(
                  'Quantity: ${extracted.quantity}',
                  style: const TextStyle(fontSize: 16),
                ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: () {
                      final newItem = InventoryItem(
                        id: DateTime.now().millisecondsSinceEpoch.toString(),
                        name: extracted.name,
                        quantity: extracted.quantity,
                        addedBy: 'You',
                        addedAt: DateTime.now(),
                      );
                      ref.read(inventoryProvider.notifier).addItem(newItem);
                      Navigator.pop(context);
                      _showTabNotice(
                        'Added ${extracted.name}${extracted.quantity != null ? " (${extracted.quantity})" : ""} to Out of Stock',
                        color: Theme.of(context).colorScheme.primary,
                        icon: Icons.check_circle,
                      );
                    },
                    child: const Text('Add to List'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Future<void> _promptManualAdd() async {
    final controller = TextEditingController();
    final result = await showDialog<String?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add item manually'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. Milk'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      final newItem = InventoryItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: result,
        quantity: null,
        addedBy: 'You',
        addedAt: DateTime.now(),
      );
      ref.read(inventoryProvider.notifier).addItem(newItem);
      _showTabNotice(
        'Item added',
        color: Theme.of(context).colorScheme.primary,
        icon: Icons.check_circle,
      );
    }
    // reset error state after manual flow
    setState(() {
      _showError = false;
      _canManualAdd = false;
      _errorMessage = '';
    });
  }

  // Removed unused _stopVoiceInput helper; voice stop logic is handled inline where needed.

  @override
  Widget build(BuildContext context) {
    final outOfStockItemsAsync = ref.watch(outOfStockProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Out of Stock'),
        actions: [
          if (outOfStockItemsAsync.hasValue && outOfStockItemsAsync.value!.isNotEmpty)
            IconButton(
              tooltip: 'Push all to family space',
              icon: const Icon(Icons.group_add_outlined),
              onPressed: () async {
                await ref.read(familySpaceProvider.notifier).addItems(
                      outOfStockItemsAsync.value!,
                    );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('All out-of-stock items pushed to family space')),
                  );
                }
              },
            ),
        ],
      ),
      body: Stack(
        children: [
          outOfStockItemsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => Center(child: Text('Error: $err')),
            data: (outOfStockItems) {
              if (outOfStockItems.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 64,
                        color: Colors.grey.shade300,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'All stocked up!',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: Colors.grey.shade500,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap the mic to add items that run out.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.only(
                  top: 16,
                  bottom: 100,
                  left: 16,
                  right: 16,
                ),
                itemCount: outOfStockItems.length,
                itemBuilder: (context, index) {
                  final item = outOfStockItems[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      title: Text(
                        item.quantity != null && item.quantity!.isNotEmpty
                            ? '${item.name} (${item.quantity})'
                            : item.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Row(
                          children: [
                            Icon(
                              Icons.person_outline,
                              size: 14,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${item.addedBy} • ${DateFormat("MMM d, h:mm a").format(item.addedAt)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.group_add_outlined),
                            tooltip: 'Push to Family Space',
                            color: Theme.of(context).colorScheme.secondary,
                            onPressed: () async {
                              await ref.read(familySpaceProvider.notifier).addItem(
                                    InventoryItem(
                                      id: item.id,
                                      name: item.name,
                                      quantity: item.quantity,
                                      addedBy: item.addedBy,
                                      addedAt: item.addedAt,
                                      isShopping: item.isShopping,
                                    ),
                                  );
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Pushed ${item.name} to family space')),
                                );
                              }
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: 'Delete Item',
                            color: Theme.of(context).colorScheme.error,
                            onPressed: () {
                              ref.read(inventoryProvider.notifier).removeItem(item.id);
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_shopping_cart),
                            tooltip: 'Move to Shopping List',
                            color: Theme.of(context).colorScheme.primary,
                            onPressed: () {
                              ref
                                  .read(inventoryProvider.notifier)
                                  .toggleShopping(item.id, item.isShopping);
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
          if (_isListening || _isProcessing || _showError)
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                color: Colors.black.withOpacity(0.4),
                child: Padding(
                  padding: const EdgeInsets.only(top: 16.0),
                  child: Card(
                    color: Theme.of(context).colorScheme.surface,
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_showError) ...[
                            Icon(
                              Icons.error_outline,
                              size: 48,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _errorMessage,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (_canManualAdd) ...[
                                  ElevatedButton(
                                    onPressed: _promptManualAdd,
                                    child: const Text('Add Manually'),
                                  ),
                                  const SizedBox(width: 12),
                                  OutlinedButton(
                                    onPressed: () async {
                                      final voiceService = ref.read(voiceServiceProvider);
                                      await voiceService.initialize();
                                      final ok = await voiceService.isAvailable;
                                      if (ok) {
                                        setState(() {
                                          _showError = false;
                                          _canManualAdd = false;
                                        });
                                        _startRecording();
                                      } else if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Microphone permission not granted. Please enable and try again.',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                    child: const Text('Retry Microphone'),
                                  ),
                                ] else ...[
                                  TextButton(
                                    onPressed: () {
                                      setState(() {
                                        _showError = false;
                                      });
                                    },
                                    child: const Text('Dismiss'),
                                  ),
                                ],
                              ],
                            ),
                          ] else if (_isListening) ...[
                            FadeTransition(
                              opacity: _micAnimController,
                              child: Icon(
                                Icons.mic,
                                size: 48,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Listening...',
                              style: Theme.of(context).textTheme.titleMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _listeningText,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Colors.grey.shade600,
                                  ),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 24),
                            const Text(
                              'Release to finish',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ] else if (_isProcessing) ...[
                            const SizedBox(
                              width: 48,
                              height: 48,
                              child: CircularProgressIndicator(strokeWidth: 3),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _listeningText.isNotEmpty
                                  ? 'Processing: $_listeningText'
                                  : 'Extracting item...',
                              style: Theme.of(context).textTheme.titleMedium,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            if (_processingStatus.isNotEmpty)
                              Text(
                                _processingStatus,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Colors.grey.shade600,
                                    ),
                                textAlign: TextAlign.center,
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 12.0,
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: SafeArea(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceVariant,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: TextField(
                          controller: _textController,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _submitManualEntry(),
                          maxLines: null,
                          keyboardType: TextInputType.multiline,
                          decoration: InputDecoration(
                            hintText: 'Type item or hold mic...',
                            hintStyle: TextStyle(color: Colors.grey.shade500),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 14,
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _isTyping
                        ? IgnorePointer(
                            ignoring: _isProcessing,
                            child: GestureDetector(
                              onTap: _submitManualEntry,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.2),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: _isProcessing
                                    ? const Padding(
                                        padding: EdgeInsets.all(16.0),
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Icon(
                                        Icons.send,
                                        color: Theme.of(context).colorScheme.onPrimary,
                                      ),
                              ),
                            ),
                          )
                        : Listener(
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: (_) {
                              if (!_isProcessing && !_isListening) {
                                _startRecording();
                              }
                            },
                            onPointerUp: (_) => _stopRecordingAndProcess(),
                            onPointerCancel: (_) => _stopRecordingAndProcess(),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: _isListening
                                    ? Theme.of(context).colorScheme.error
                                    : Theme.of(context).colorScheme.primaryContainer,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Icon(
                                Icons.mic,
                                color: _isListening
                                    ? Theme.of(context).colorScheme.onError
                                    : Theme.of(context).colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
