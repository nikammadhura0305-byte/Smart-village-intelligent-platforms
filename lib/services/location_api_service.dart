import 'dart:convert';
import 'package:http/http.dart' as http;

import 'api_config.dart';

class LocationApiService {
  static String get baseUrl => ApiConfig.baseUrl;

  Future<List<String>> getDistricts() async {
    return _getStringList('/auth/districts');
  }

  Future<List<String>> getTalukas(String district) async {
    return _getStringList(
      '/auth/talukas?district=${Uri.encodeQueryComponent(district)}',
    );
  }

  Future<List<Map<String, dynamic>>> getVillages({
    required String district,
    required String taluka,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/auth/villages').replace(
        queryParameters: {
          'district': district,
          'taluka': taluka,
        },
      );

      final response = await http.get(
        uri,
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Unable to load villages.');
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! List) {
        throw Exception('Invalid village response.');
      }

      return decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (e) {
      throw Exception('Failed to load villages: $e');
    }
  }

  Future<List<String>> _getStringList(String endpoint) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl$endpoint'),
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Unable to load location data.');
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! List) {
        throw Exception('Invalid location response.');
      }

      return decoded.map((item) => item.toString()).toList();
    } catch (e) {
      throw Exception('Failed to load location data: $e');
    }
  }
}
