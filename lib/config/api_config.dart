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
  static const String _envGoogleWebClientId =
      String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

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

  /// Google Maps API key for Directions / Places / Geocoding.
  static String get googleMapsApiKey =>
      _envMapsKey.isNotEmpty ? _envMapsKey : 'YOUR_GOOGLE_MAPS_API_KEY';

  /// Optional Google OAuth **Web** Client ID used as `serverClientId` so
  /// Android/iOS return a verifiable `idToken` for the backend.
  static String? get googleWebClientId =>
      _envGoogleWebClientId.isNotEmpty ? _envGoogleWebClientId : null;

  static const Duration requestTimeout = Duration(seconds: 25);
}
