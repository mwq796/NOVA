/// Central configuration for the NOVA mobile app.
///
/// Change [apiBaseUrl] to your laptop's LAN IP (e.g. http://192.168.1.10:8000/api)
/// when testing on a physical Android phone on the same Wi-Fi.
class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api',
  );
}
