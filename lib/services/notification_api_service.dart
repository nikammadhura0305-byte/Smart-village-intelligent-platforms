import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'auth_api_service.dart';

class NotificationApiService {
  static final NotificationApiService instance =
      NotificationApiService._internal();

  factory NotificationApiService() => instance;

  NotificationApiService._internal();

  static String get baseUrl => ApiConfig.baseUrl;

  /// Fetch notifications for the logged in user
  Future<List<Map<String, dynamic>>> getNotifications() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/notifications'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 15));

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
        return [];
      }

      throw NotificationApiException(
        'Unable to load notifications: ${decoded is Map ? decoded['detail'] : ''}',
      );
    } catch (e) {
      if (e is NotificationApiException) rethrow;
      throw NotificationApiException('Notification error: $e');
    }
  }
}

class NotificationApiException implements Exception {
  final String message;

  const NotificationApiException(this.message);

  @override
  String toString() => message;
}
