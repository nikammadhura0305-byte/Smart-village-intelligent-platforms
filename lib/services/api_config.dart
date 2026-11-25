import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

/// Centralized API configuration for GramSaksham.
class ApiConfig {
  static String? _customBaseUrl;

  /// Override default base URL (useful for local network testing or physical device)
  static void setBaseUrl(String url) {
    _customBaseUrl = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  /// Returns the appropriate backend base URL:
  /// - Android emulator: http://10.0.2.2:8000/api/v1
  /// - Web / Windows / macOS / Linux: http://127.0.0.1:8000/api/v1
  static String get baseUrl {
    if (_customBaseUrl != null && _customBaseUrl!.isNotEmpty) {
      return _customBaseUrl!;
    }
    if (kIsWeb) {
      return 'http://localhost:8000/api/v1';
    }
    try {
      if (Platform.isAndroid) {
        return 'http://127.0.0.1:8000/api/v1';
      }
    } catch (_) {}
    return 'http://127.0.0.1:8000/api/v1';
  }
}
