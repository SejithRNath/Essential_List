import re

with open('lib/features/inventory/presentation/screens/home_screen.dart', 'r', encoding='utf-8') as f:
    text = f.read()

text = text.replace(
    '  bool _canManualAdd = false;\n\n  late AnimationController _micAnimController;',
    '  bool _canManualAdd = false;\n  final TextEditingController _textController = TextEditingController();\n  bool _isTyping = false;\n\n  late AnimationController _micAnimController;'
)

init_state = '''  @override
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
  }'''
text = re.sub(r'  @override\n  void initState\(\) \{.*?  \}', init_state, text, flags=re.DOTALL)

dispose_meth = '''  @override
  void dispose() {
    _micAnimController.dispose();
    _textController.dispose();
    super.dispose();
  }'''
text = re.sub(r'  @override\n  void dispose\(\) \{.*?  \}', dispose_meth, text, flags=re.DOTALL)

submit_meth = '''  Future<void> _submitManualEntry() async {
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

  Future<void> _startRecording() async {'''
text = text.replace('  Future<void> _startRecording() async {', submit_meth)

bottom_bar = '''          // Bottom Input Bar
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 12.0),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  )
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
                            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _isTyping
                        ? FloatingActionButton(
                            onPressed: _submitManualEntry,
                            elevation: 2,
                            tooltip: 'Add item',
                            shape: const CircleBorder(),
                            child: const Icon(Icons.send),
                          )
                        : GestureDetector(
                            onLongPressStart: (_) => _startRecording(),
                            onLongPressEnd: (_) => _stopRecordingAndProcess(),
                            onLongPressCancel: () => _stopRecordingAndProcess(),
                            child: FloatingActionButton(
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(key: Key('hold_mic'), content: Text('Long-press and hold the microphone to talk.'), duration: Duration(seconds: 2)),
                                );
                              },
                              elevation: 2,
                              tooltip: 'Hold to record',
                              shape: const CircleBorder(),
                              child: const Icon(Icons.mic),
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
}'''
text = re.sub(r'        \],\n      \),\n      floatingActionButton:.*$', bottom_bar, text, flags=re.DOTALL)

with open('lib/features/inventory/presentation/screens/home_screen.dart', 'w', encoding='utf-8') as f:
    f.write(text)
