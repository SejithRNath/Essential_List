import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:permission_handler/permission_handler.dart';
import '../config/api_keys.dart';

// Represents an item extracted from speech
class ExtractedItem {
  final String name;
  final String? quantity;

  ExtractedItem({required this.name, this.quantity});
}

class VoiceService {
  final SpeechToText _speechToText = SpeechToText();
  bool _isInitialized = false;

  Future<void> initialize() async {
    if (!_isInitialized) {
      // Explicitly request microphone permission
      var status = await Permission.microphone.request();
      if (status != PermissionStatus.granted) {
        debugPrint("Microphone permission not granted.");
        return;
      }

      _isInitialized = await _speechToText.initialize(
        onError: (error) => debugPrint("Speech recognition error: ${error.errorMsg}"),
        onStatus: (status) => debugPrint("Speech recognition status: $status"),
      );
    }
  }

  bool get isListening => _speechToText.isListening;

  Future<void> startListening(Function(String) onResult) async {
    if (!_isInitialized) await initialize();
    
    if (_isInitialized) {
      await _speechToText.listen(
        onResult: (result) {
          debugPrint("Speech result: '${result.recognizedWords}' (final: ${result.finalResult})");
          if (result.recognizedWords.isNotEmpty) {
            // Call onResult for all text so UI updates in real time
            onResult(result.recognizedWords);
          }
        },
        listenFor: const Duration(seconds: 8), // Longer timeout for full sentences
        pauseFor: const Duration(seconds: 3),  // Wait for pause before considering done
        partialResults: true, // Show intermediate results for UX feedback
      );
    } else {
      // If STT isn't available, surface an error instead of using a mock.
      debugPrint("STT not available on this device.");
      throw StateError('Speech-to-text not available on this device');
    }
  }

  Future<void> stopListening() async {
    if (_speechToText.isListening) {
      await _speechToText.stop();
    }
  }

  // Uses Gemini API to extract item and quantity (with callback for status)
  Future<ExtractedItem?> extractItemFromText(
    String speech, {
    Function(String)? onStatusChange,
  }) async {
    final startTime = DateTime.now();
    debugPrint("*** Extracting item from text: '$speech'");
    onStatusChange?.call("Analyzing...");
    
    // STEP 1: Attempt local extraction first (fast!)
    final localExtracted = _extractItemLocally(speech);
    if (localExtracted != null) {
      debugPrint("✓ Local Extraction: name='${localExtracted.name}', quantity='${localExtracted.quantity}' (${DateTime.now().difference(startTime).inMilliseconds}ms)");
      return localExtracted;
    }
    
    debugPrint("Local extraction failed, falling back to Gemini...");
    onStatusChange?.call("Using AIFallback...");

    // STEP 2: Fallback to Gemini API if local fails
    if (!ApiKeys.isConfigured) {
      debugPrint("API Key not configured! Returning generic fallback.");
      return _fallbackExtraction(speech); // Absolute last resort
    }

    try {
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: ApiKeys.geminiApiKey,
        generationConfig: GenerationConfig(
          maxOutputTokens: 10,
          temperature: 0,
        ),
        systemInstruction: Content.system('''You are a household item extractor. The user will say a phrase indicating something has run out or needs to be bought at home. Extract the item name and the quantity if mentioned. 
Return the output EXACTLY in this format: ITEM|QUANTITY 
If no quantity is mentioned, just return: ITEM|

Examples:
Input: rice is over -> Output: Rice|
Input: we ran out of 2 liters of cooking oil -> Output: Cooking Oil|2 liters
Input: milk finished -> Output: Milk|
Input: i need 2kg of rice -> Output: Rice|2kg
Input: no more soap -> Output: Soap|''')
      );

      debugPrint("Sending to Gemini...");
      final response = await model.generateContent([Content.text(speech)]);
      final responseText = response.text?.trim() ?? 'Unknown Item';
      
      final elapsed = DateTime.now().difference(startTime);
      debugPrint("✓ Gemini Extraction raw: '$responseText' (${elapsed.inMilliseconds}ms)");
      
      String extractedName = responseText;
      String? extractedQuantity;
      
      if (responseText.contains('|')) {
        final parts = responseText.split('|');
        extractedName = parts[0].trim();
        if (parts.length > 1 && parts[1].trim().isNotEmpty) {
          extractedQuantity = parts[1].trim();
        }
      }
      
      return ExtractedItem(name: extractedName, quantity: extractedQuantity);

    } catch (e) {
      debugPrint("✗ Gemini Extraction failed: $e");
      onStatusChange?.call("AI failed, trying generic fallback...");
      return _fallbackExtraction(speech);
    }
  }

  ExtractedItem? _extractItemLocally(String speech) {
    final text = speech.toLowerCase().trim();

    // Look for quantity like "2kg of", "2 kg", "3 liters"
    String? quantity;
    final qtyRegExp = RegExp(r'(\d+(?:\.\d+)?)\s*(kg|g|l|ml|liters|litres|kilos|grams|packs|bottles|cups|pieces|pcs)\b');
    final match = qtyRegExp.firstMatch(text);
    if (match != null) {
      quantity = match.group(0);
    }

    // Common trigger phrases
    final patterns = [
      "is over", "are over",
      "ran out of", "run out of",
      "we are out of", "we're out of",
      "is finished", "are finished",
      "no more", "out of",
      "is empty", "are empty",
      "is done", "finished",
      "getting low", "almost over",
      "nearly finished", "running out of",
      "i need", "we need", "add"
    ];

    for (final pattern in patterns) {
      if (text.contains(pattern)) {
        String item = text
          .replaceAll(pattern, '')
          .replaceAll(qtyRegExp, '') // remove quantity from item name
          .replaceAll(RegExp(r'\b(of|the|a|an|we|i|our|my|some)\b'), '')
          .trim();
        if (item.isNotEmpty) {
          return ExtractedItem(
            name: item[0].toUpperCase() + item.substring(1),
            quantity: quantity,
          );
        }
      }
    }
    return null;
  }

  ExtractedItem _fallbackExtraction(String text) {
    final lowerText = text.toLowerCase().trim();
    
    // Common grocery item patterns (for better fallback)
    final commonItems = {
      'milk': 'milk',
      'bread': 'bread',
      'eggs': 'eggs',
      'butter': 'butter',
      'cheese': 'cheese',
      'coffee': 'coffee',
      'tea': 'tea',
      'juice': 'juice',
      'water': 'water',
      'apples': 'apples',
      'bananas': 'bananas',
      'lettuce': 'lettuce',
      'tomato': 'tomato',
    };

    // Check if text contains any common items
    for (var item in commonItems.entries) {
      if (lowerText.contains(item.key)) {
        return ExtractedItem(name: item.value, quantity: null);
      }
    }

    // Extract last significant word (usually the item)
    final words = lowerText.split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !['a', 'an', 'the', 'of', 'and'].contains(w))
        .toList();
    
    if (words.isNotEmpty) {
      String possibleName = words.last;
      return ExtractedItem(
        name: possibleName[0].toUpperCase() + possibleName.substring(1),
        quantity: null,
      );
    }

    return ExtractedItem(name: "Item", quantity: null);
  }

  /// Check if speech-to-text is available on this device
  Future<bool> get isAvailable async {
    if (!_isInitialized) await initialize();
    return _isInitialized;
  }
}

final voiceServiceProvider = Provider<VoiceService>((ref) {
  return VoiceService();
});
