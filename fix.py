import re

with open('lib/features/inventory/presentation/screens/home_screen.dart', 'r', encoding='utf-8') as f:
    text = f.read()

new_methods = r'''
  Future<void> _startRecording() async {
    final voiceService = ref.read(voiceServiceProvider);
    
    setState(() {
      _isListening = true;
      _listeningText = "Listening...";
      _showError = false;
      _processingStatus = "";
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
      final isSttUnavailable = e is StateError && e.toString().toLowerCase().contains('speech-to-text');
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
    
    setState(() {
      _isListening = false;
      _isProcessing = true;
      _processingStatus = "Processing speech...";
    });

    final finalText = _listeningText;
    if (finalText == "Listening..." || finalText.trim().isEmpty) {
        setState(() {
          _isProcessing = false;
          _showError = true;
          _errorMessage = "No speech detected.";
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
          _errorMessage = "Could not extract item. Try again.";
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
              Text('Name: ${extracted.name}', style: const TextStyle(fontSize: 16)),
              if (extracted.quantity != null)
                Text('Quantity: ${extracted.quantity}', style: const TextStyle(fontSize: 16)),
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
                      ScaffoldMessenger.of(context).showSnackBar(
                         SnackBar(
                          content: Row(
                            children: [
                              const Icon(Icons.check_circle, color: Colors.white),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text('Added ${extracted.name}${extracted.quantity != null ? " (" + extracted.quantity! + ")" : ""} to Out of Stock'),
                              ),
                            ],
                          ),
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          duration: const Duration(seconds: 2),
                        ),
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

'''

text = re.sub(r'  Future<void> _handleVoiceInput\(\) async \{.*?\n  Future<void> _promptManualAdd', new_methods + '  Future<void> _promptManualAdd', text, flags=re.DOTALL)

fab_replacement = r'''      floatingActionButton: GestureDetector(
        onLongPressStart: (_) => _startRecording(),
        onLongPressEnd: (_) => _stopRecordingAndProcess(),
        onLongPressCancel: () => _stopRecordingAndProcess(),
        child: FloatingActionButton(
          onPressed: () {},
          tooltip: 'Hold to record item out of stock',
          child: const Icon(Icons.mic, size: 28),
        ),
      ),'''

text = re.sub(r'      floatingActionButton: FloatingActionButton\(.*?\),', fab_replacement, text, flags=re.DOTALL)

text = re.sub(r'                          TextButton\(\s*onPressed: _stopVoiceInput,\s*child: const Text\(\"Cancel\"\),\s*\),', r'                          const Text("Release to finish", style: TextStyle(color: Colors.grey)),', text)

text = re.sub(r'                                      _handleVoiceInput\(\);', r'                                      _startRecording();', text)

with open('lib/features/inventory/presentation/screens/home_screen.dart', 'w', encoding='utf-8') as f:
    f.write(text)

print('Updated successfully')
