import re

with open('lib/features/inventory/presentation/screens/home_screen.dart', 'r', encoding='utf-8') as f:
    text = f.read()

custom_mic_button = r'''                        : GestureDetector(
                            onLongPressStart: (_) => _startRecording(),
                            onLongPressEnd: (_) => _stopRecordingAndProcess(),
                            onLongPressCancel: () => _stopRecordingAndProcess(),
                            onTap: () {
                              ScaffoldMessenger.of(context).clearSnackBars();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text(
                                    'Long-press and hold to talk.',
                                    textAlign: TextAlign.center,
                                  ),
                                  duration: const Duration(seconds: 2),
                                  behavior: SnackBarBehavior.floating,
                                  margin: EdgeInsets.only(
                                    bottom: 80,
                                    left: 40,
                                    right: 40,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                              );
                            },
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
                          ),'''

pattern = r'                        : GestureDetector\([\s\S]*?child: const Icon\(Icons\.mic\),\n\s*\),\n\s*\),'
text = re.sub(pattern, custom_mic_button, text)

send_button_pattern = r'''                    _isTyping\s*\?\s*FloatingActionButton\([\s\S]*?child: const Icon\(Icons\.send\),\s*\)'''

new_send_button = r'''                    _isTyping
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
                                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                      )
                                    : Icon(
                                        Icons.send,
                                        color: Theme.of(context).colorScheme.onPrimary,
                                      ),
                              ),
                            ),
                          )'''

text = re.sub(send_button_pattern, new_send_button, text)

with open('lib/features/inventory/presentation/screens/home_screen.dart', 'w', encoding='utf-8') as f:
    f.write(text)

print("Done")