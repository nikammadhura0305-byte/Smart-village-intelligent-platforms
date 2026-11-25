import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'auth_api_service.dart';

class AiApiService {
  static final AiApiService instance = AiApiService._internal();

  factory AiApiService() => instance;

  AiApiService._internal();

  static String get baseUrl => ApiConfig.baseUrl;

  /// Call backend AI engine to classify complaint and predict severity
  Future<Map<String, dynamic>> analyzeComplaint({
    required String complaintText,
    String language = 'marathi',
    int? affectedPeople,
    int locationImportance = 0,
    String? mediaType,
    int? sizeBytes,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final body = {
      'complaint_text': complaintText.trim(),
      'language': language.toLowerCase(),
      if (affectedPeople != null) 'affected_people': affectedPeople,
      'location_importance': locationImportance,
      if (mediaType != null) 'evidence_media_type': mediaType,
      if (sizeBytes != null) 'evidence_size_bytes': sizeBytes,
    };

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/ai/analyze-complaint'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 25));

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }

      String message = 'AI analysis could not be completed.';
      if (decoded is Map && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      }
      throw AiApiException(message, statusCode: response.statusCode);
    } on TimeoutException {
      throw const AiApiException(
          'AI analysis timed out. Check backend connectivity.');
    } on AiApiException {
      rethrow;
    } catch (e) {
      throw AiApiException('Unable to reach AI service: $e');
    }
  }
}

class AiApiException implements Exception {
  final String message;
  final int? statusCode;

  const AiApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}
