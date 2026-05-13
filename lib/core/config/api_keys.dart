import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiKeys {
  static String get geminiApiKey {
    // Check flutter_dotenv
    return dotenv.env['GEMINI_API_KEY'] ?? 'AIzaSyB6K100eMDnMzf_iIVut-UicuKhlWvWbYg';
  }
  
  static bool get isConfigured {
    final key = geminiApiKey;
    return key.isNotEmpty && key != 'YOUR_GEMINI_API_KEY';
  }
}
