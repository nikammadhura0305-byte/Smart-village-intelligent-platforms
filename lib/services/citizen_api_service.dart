import 'dart:convert';
import 'package:http/http.dart' as http;

import '../language/app_language.dart';
import 'api_config.dart';
import 'auth_api_service.dart';

class CitizenApiService {
  CitizenApiService._();
  static final CitizenApiService instance = CitizenApiService._();

  String get baseUrl => ApiConfig.baseUrl;

  /// Fetch active announcements and emergency alerts for the citizen's village
  Future<List<Map<String, dynamic>>> getAnnouncements() async {
    try {
      final headers = await AuthApiService.instance.getAuthHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/complaints/announcements'), headers: headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is List) {
          return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Fetch verified 9-Domain public infrastructure assets for the citizen's village
  Future<List<Map<String, dynamic>>> getVillageFacilities() async {
    try {
      final headers = await AuthApiService.instance.getAuthHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/complaints/village-facilities'), headers: headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is List) {
          return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Submit citizen feedback, rating, or village improvement suggestion
  Future<bool> submitFeedback({
    required String feedbackType,
    required int rating,
    required String comment,
    int? complaintId,
    String? serviceId,
  }) async {
    try {
      final headers = await AuthApiService.instance.getAuthHeaders();
      headers['Content-Type'] = 'application/json';

      final body = jsonEncode({
        'feedback_type': feedbackType,
        'rating': rating,
        'comment': comment.trim(),
        'complaint_id': complaintId,
        'service_id': serviceId,
      });

      final response = await http
          .post(Uri.parse('$baseUrl/complaints/feedback'), headers: headers, body: body)
          .timeout(const Duration(seconds: 15));

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Fetch verified village profile and demographics
  Future<Map<String, dynamic>> getVillageProfile() async {
    try {
      final lang = AppLanguage.instance.locale.languageCode;
      final headers = await AuthApiService.instance.getAuthHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/documents/village-profile?lang=$lang'), headers: headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
      return {};
    } catch (_) {
      return {};
    }
  }

  /// Fetch village development plans & budget projects
  Future<List<Map<String, dynamic>>> getDevelopmentInfo() async {
    try {
      final lang = AppLanguage.instance.locale.languageCode;
      final headers = await AuthApiService.instance.getAuthHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/documents/development-info?lang=$lang'), headers: headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is List) {
          return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Fetch verified government schemes catalogue
  Future<List<Map<String, dynamic>>> getSchemes() async {
    try {
      final lang = AppLanguage.instance.locale.languageCode;
      final headers = await AuthApiService.instance.getAuthHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/documents/schemes?lang=$lang'), headers: headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is List) {
          return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Fetch citizen's submitted document applications
  Future<List<Map<String, dynamic>>> getMyApplications() async {
    try {
      final headers = await AuthApiService.instance.getAuthHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/documents/my-applications'), headers: headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is List) {
          return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }
}
