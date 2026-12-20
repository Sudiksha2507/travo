import 'package:flutter/foundation.dart';

class ApiConfig {
  static const String _envApiUrl = String.fromEnvironment('TRAVO_API_URL');
  static const String _envWsUrl = String.fromEnvironment('TRAVO_WS_URL');

  static String get baseUrl {
    if (_envApiUrl.isNotEmpty) {
      return _envApiUrl.endsWith('/')
          ? _envApiUrl.substring(0, _envApiUrl.length - 1)
          : _envApiUrl;
    }
    if (kIsWeb) {
      return 'http://localhost:8080';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }

  static String get liveWsUrl {
    if (_envWsUrl.isNotEmpty) {
      return _envWsUrl;
    }
    if (_envApiUrl.isNotEmpty) {
      final base = baseUrl;
      if (base.startsWith('https://')) {
        return 'wss://${base.substring(8)}/live';
      }
      if (base.startsWith('http://')) {
        return 'ws://${base.substring(7)}/live';
      }
      return '$base/live';
    }
    if (kIsWeb) {
      return 'ws://localhost:8080/live';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'ws://10.0.2.2:8080/live';
    }
    return 'ws://localhost:8080/live';
  }
}
