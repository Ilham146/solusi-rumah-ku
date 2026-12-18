class ApiConfig {
  const ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api/v1',
  );

  static const String hostHeader = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'api.localhost',
  );

  static const String reverbAppKey = String.fromEnvironment(
    'REVERB_APP_KEY',
    defaultValue: '',
  );

  static const String reverbWsUrl = String.fromEnvironment(
    'REVERB_WS_URL',
    defaultValue: '',
  );

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 15);

  static Uri? resolveReverbUri({
    String? baseUrlOverride,
    String? wsUrlOverride,
    String? appKeyOverride,
  }) {
    final appKey = (appKeyOverride ?? reverbAppKey).trim();
    if (appKey.isEmpty) {
      return null;
    }

    final rawOverride = (wsUrlOverride ?? reverbWsUrl).trim();
    final source = rawOverride.isNotEmpty
        ? Uri.parse(rawOverride)
        : Uri.parse(baseUrlOverride ?? baseUrl);

    final scheme = switch (source.scheme.toLowerCase()) {
      'https' || 'wss' => 'wss',
      _ => 'ws',
    };

    return Uri(
      scheme: scheme,
      host: source.host,
      port: source.hasPort ? source.port : null,
      path: '/app/$appKey',
      queryParameters: const {
        'protocol': '7',
        'client': 'srk-flutter',
        'version': '1.0',
        'flash': 'false',
      },
    );
  }
}