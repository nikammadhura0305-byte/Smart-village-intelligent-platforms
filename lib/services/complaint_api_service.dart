import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'auth_api_service.dart';

class ComplaintApiService {
  static final ComplaintApiService instance = ComplaintApiService._internal();

  factory ComplaintApiService() => instance;

  ComplaintApiService._internal();

  static String get baseUrl => ApiConfig.baseUrl;

  /// Submit a new complaint to FastAPI backend
  Future<Map<String, dynamic>> submitComplaint({
    required String complaintText,
    String language = 'marathi',
    int? affectedPeople,
    int locationImportance = 0,
    String? lane,
    String? laneNumber,
    String? exactLocation,
    String? area,
    double? latitude,
    double? longitude,
    String? evidenceUrl,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final body = {
      'complaint_text': complaintText.trim(),
      'language': language.toLowerCase(),
      if (affectedPeople != null) 'affected_people': affectedPeople,
      'location_importance': locationImportance,
      if (lane != null && lane.isNotEmpty) 'lane': lane.trim(),
      if (laneNumber != null && laneNumber.isNotEmpty)
        'lane_number': laneNumber.trim(),
      if (exactLocation != null && exactLocation.isNotEmpty)
        'exact_location': exactLocation.trim(),
      if (area != null && area.isNotEmpty) 'area': area.trim(),
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (evidenceUrl != null && evidenceUrl.isNotEmpty)
        'evidence_url': evidenceUrl,
    };

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/complaints'),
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

      String message = 'Failed to submit complaint.';
      if (decoded is Map && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      }
      throw ComplaintApiException(message, statusCode: response.statusCode);
    } on TimeoutException {
      throw const ComplaintApiException('Complaint submission timed out. Check connection.');
    } on ComplaintApiException {
      rethrow;
    } catch (e) {
      throw ComplaintApiException('Unable to reach server: $e');
    }
  }

  /// Upload photo or video evidence for a complaint
  Future<Map<String, dynamic>> uploadEvidence({
    required int complaintId,
    required String filename,
    required String mediaType,
    required Uint8List bytes,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final base64Content = base64Encode(bytes);

    final body = {
      'filename': filename,
      'media_type': mediaType,
      'content_base64': base64Content,
    };

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/complaints/$complaintId/evidence'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 35));

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }

      String message = 'Failed to upload evidence.';
      if (decoded is Map && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      }
      throw ComplaintApiException(message, statusCode: response.statusCode);
    } catch (e) {
      if (e is ComplaintApiException) rethrow;
      throw ComplaintApiException('Evidence upload error: $e');
    }
  }

  /// Get list of complaints submitted by the current logged-in citizen
  Future<List<Map<String, dynamic>>> getCitizenComplaints() async {
    final headers = await AuthApiService.instance.getAuthHeaders();

    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/complaints'),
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

      String message = 'Unable to fetch complaints.';
      if (decoded is Map && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      }
      throw ComplaintApiException(message, statusCode: response.statusCode);
    } on TimeoutException {
      throw const ComplaintApiException('Request timed out while loading complaints.');
    } on ComplaintApiException {
      rethrow;
    } catch (e) {
      throw ComplaintApiException('Error loading complaints: $e');
    }
  }

  /// Get details of a single complaint
  Future<Map<String, dynamic>> getComplaintDetail(int complaintId) async {
    final headers = await AuthApiService.instance.getAuthHeaders();

    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/complaints/$complaintId'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 15));

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }

      String message = 'Unable to fetch complaint details.';
      if (decoded is Map && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      }
      throw ComplaintApiException(message, statusCode: response.statusCode);
    } catch (e) {
      if (e is ComplaintApiException) rethrow;
      throw ComplaintApiException('Error fetching complaint: $e');
    }
  }

  /// Citizen peer-verification for complaint resolution
  Future<Map<String, dynamic>> submitVerification({
    required int complaintId,
    required bool solved,
    String? reason,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final body = {
      'solved': solved,
      if (reason != null && reason.isNotEmpty) 'reason': reason.trim(),
    };

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/complaints/$complaintId/verification'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw ComplaintApiException('Verification failed: ${decoded['detail']}');
    } catch (e) {
      if (e is ComplaintApiException) rethrow;
      throw ComplaintApiException('Error submitting verification: $e');
    }
  }

  /// Send message to GramSaksham AI Assistant
  Future<Map<String, dynamic>> sendChatMessage({
    required String message,
    String language = 'marathi',
    int? complaintId,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final body = {
      'message': message.trim(),
      'language': language.toLowerCase(),
      if (complaintId != null) 'complaint_id': complaintId,
    };

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/ai/chat'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw ComplaintApiException('AI Chat failed: ${decoded['detail']}');
    } catch (e) {
      if (e is ComplaintApiException) rethrow;
      throw ComplaintApiException('AI Assistant communication error: $e');
    }
  }
}

class ComplaintApiException implements Exception {
  final String message;
  final int? statusCode;

  const ComplaintApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}
