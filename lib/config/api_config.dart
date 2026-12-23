/// Central configuration for connecting the mobile app to the Node.js/MongoDB API server.
///
/// Override at build/run time for physical phones or production servers:
/// ```bash
/// flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000
/// flutter build apk --dart-define=API_BASE_URL=https://your-api.onrender.com
/// flutter build ipa --dart-define=API_BASE_URL=https://your-api.onrender.com
/// ```
class ApiConfig {
  const ApiConfig._();

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _envAiUrl = String.fromEnvironment('AI_MODEL_URL');
  static const String _envMapsKey = String.fromEnvironment('GOOGLE_MAPS_API_KEY');

  /// Live Vercel backend URL (connected to MongoDB Atlas).
  static const String defaultProductionUrl =
      'https://road-safety-app1.vercel.app';

  /// Base URL of the RoadSafety backend server (no trailing slash).
  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl.endsWith('/')
          ? _envBaseUrl.substring(0, _envBaseUrl.length - 1)
          : _envBaseUrl;
    }

    return defaultProductionUrl;
  }

  /// Base URL of the Deployment AI Model server (`ai_deployment/api_server.py`).
  static String get aiModelBaseUrl {
    if (_envAiUrl.isNotEmpty) {
      return _envAiUrl.endsWith('/')
          ? _envAiUrl.substring(0, _envAiUrl.length - 1)
          : _envAiUrl;
    }
    return 'http://10.0.2.2:8000';
  }

  /// Google Maps API key for Maps JavaScript API / Places (New) / Routes API.
  static const String _defaultMapsApiKey =
      'AIzaSyB2esdCa61Y_TqYd50AirlVfFgvR8neqTI';

  static String get googleMapsApiKey =>
      _envMapsKey.isNotEmpty ? _envMapsKey : _defaultMapsApiKey;

  static const Duration requestTimeout = Duration(seconds: 25);
}
