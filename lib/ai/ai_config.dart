import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_manager/ai/gemini_service.dart';
import 'package:task_manager/utils/constants.dart';

/// Stores the user's Gemini settings and builds a [GeminiService] from them.
///
/// The key is entered by the user and kept on-device in [SharedPreferences],
/// like the rest of the app's data. It is never bundled into the app.
class AiConfig {
  final SharedPreferences _prefs;
  final http.Client? _httpClient;

  /// [httpClient] lets tests (or a proxy setup) replace the network layer.
  AiConfig(this._prefs, {http.Client? httpClient}) : _httpClient = httpClient;

  String get apiKey => (_prefs.getString(Constants.geminiApiKeyKey) ?? '').trim();

  String get model {
    final String saved = (_prefs.getString(Constants.geminiModelKey) ?? '').trim();
    return saved.isEmpty ? GeminiService.defaultModel : saved;
  }

  bool get isConfigured => apiKey.isNotEmpty;

  Future<void> save({required String apiKey, required String model}) async {
    final String key = apiKey.trim();
    if (key.isEmpty) {
      await _prefs.remove(Constants.geminiApiKeyKey);
    } else {
      await _prefs.setString(Constants.geminiApiKeyKey, key);
    }
    final String name = model.trim();
    if (name.isEmpty || name == GeminiService.defaultModel) {
      await _prefs.remove(Constants.geminiModelKey);
    } else {
      await _prefs.setString(Constants.geminiModelKey, name);
    }
  }

  /// Returns null when no API key has been set yet.
  GeminiService? createService() {
    if (!isConfigured) return null;
    return GeminiService(apiKey: apiKey, model: model, client: _httpClient);
  }
}
