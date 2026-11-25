import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_config.dart';

class AuthApiService {
  static final AuthApiService instance = AuthApiService._internal();

  factory AuthApiService() => instance;

  AuthApiService._internal();

  static String get baseUrl => ApiConfig.baseUrl;

  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static const String _tokenKey = 'jwt_access_token';

  // Fallback memory cache for token if secure storage fails on desktop/web
  String? _inMemoryToken;

  /// User login with email or 10-digit mobile number
  Future<Map<String, dynamic>> login({
    required String identifier,
    required String password,
  }) async {
    final response = await _post(
      '/auth/login',
      {
        'identifier': identifier.trim(),
        'password': password,
      },
    );

    await _saveToken(response);

    if (response['user'] is Map<String, dynamic>) {
      await saveUserProfile(Map<String, dynamic>.from(response['user']));
    }

    return response;
  }

  /// Register a citizen account
  Future<Map<String, dynamic>> registerCitizen(
    Map<String, dynamic> payload,
  ) async {
    final response = await _post(
      '/auth/register',
      payload,
    );

    if (response['access_token'] != null) {
      await _saveToken(response);
    }
    if (response['user'] is Map<String, dynamic>) {
      await saveUserProfile(Map<String, dynamic>.from(response['user']));
    }

    return response;
  }

  /// Register a village officer account (requires admin approval)
  Future<Map<String, dynamic>> registerOfficer(
    Map<String, dynamic> payload,
  ) async {
    return _post(
      '/auth/register-officer',
      payload,
    );
  }

  /// Request a password reset OTP via email or mobile SMS
  Future<Map<String, dynamic>> forgotPassword(
    String identifier, {
    String channel = 'auto',
  }) async {
    return _post(
      '/auth/forgot-password',
      {
        'email': identifier.trim(),
        'channel': channel,
      },
    );
  }

  /// Verify OTP validity before setting new password
  Future<Map<String, dynamic>> verifyOtp({
    required String identifier,
    required String otp,
  }) async {
    return _post(
      '/auth/verify-otp',
      {
        'email': identifier.trim(),
        'otp': otp.trim(),
      },
    );
  }

  /// Reset password using identifier (email or mobile), 6-digit OTP, and new password
  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final response = await _post(
      '/auth/reset-password',
      {
        'email': email.trim(),
        'otp': otp.trim(),
        'new_password': newPassword,
      },
    );

    final message = response['message']?.toString() ?? '';
    if (message.toLowerCase().contains('invalid') ||
        message.toLowerCase().contains('expired')) {
      throw AuthApiException(message);
    }

    return response;
  }

  /// Fetch currently authenticated user's profile with village info
  Future<Map<String, dynamic>> getCurrentUser() async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw const AuthApiException('User is not logged in.');
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/users/me'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          await saveUserProfile(decoded);
          return decoded;
        }
      }

      String message = 'Unable to fetch user profile.';
      if (decoded is Map<String, dynamic> && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      }
      throw AuthApiException(message, statusCode: response.statusCode);
    } on TimeoutException {
      throw const AuthApiException('Connection timed out while fetching profile.');
    } on AuthApiException {
      rethrow;
    } catch (_) {
      // Fallback to cached profile if offline
      final cached = await getCachedUserProfile();
      if (cached != null) return cached;
      throw const AuthApiException('Unable to reach server. Please check your connection.');
    }
  }

  /// Helper for sending JSON POST requests
  Future<Map<String, dynamic>> _post(
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl$endpoint'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        throw const AuthApiException('Unexpected server response format.');
      }

      String message = 'Request failed. Please try again.';
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is String) {
          message = detail;
        } else if (detail is List) {
          message = detail
              .map((item) =>
                  item is Map ? item['msg'] ?? item.toString() : item.toString())
              .join(', ');
        }
      }

      throw AuthApiException(
        message,
        statusCode: response.statusCode,
      );
    } on TimeoutException {
      throw const AuthApiException(
        'Server connection timed out. Please check if backend is running.',
      );
    } on FormatException {
      throw const AuthApiException('Invalid response from server.');
    } on AuthApiException {
      rethrow;
    } catch (e) {
      throw AuthApiException(
        'Unable to connect to the server at $baseUrl: $e',
      );
    }
  }

  Future<void> _saveToken(Map<String, dynamic> response) async {
    final token = response['access_token'];
    if (token is! String || token.isEmpty) {
      throw const AuthApiException(
        'Authentication succeeded but no access token was received.',
      );
    }

    _inMemoryToken = token;
    try {
      await _secureStorage.write(key: _tokenKey, value: token);
    } catch (_) {
      // Fallback to SharedPreferences if secure storage is unavailable
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
    }
  }

  /// Retrieve the stored JWT token
  Future<String?> getToken() async {
    if (_inMemoryToken != null && _inMemoryToken!.isNotEmpty) {
      return _inMemoryToken;
    }
    try {
      final token = await _secureStorage.read(key: _tokenKey);
      if (token != null && token.isNotEmpty) {
        _inMemoryToken = token;
        return token;
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    final fallback = prefs.getString(_tokenKey);
    _inMemoryToken = fallback;
    return fallback;
  }

  /// Returns authenticated authorization headers
  Future<Map<String, String>> getAuthHeaders() async {
    final token = await getToken();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  /// Save non-sensitive user profile information into SharedPreferences
  Future<void> saveUserProfile(Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    if (user['id'] != null) await prefs.setInt('user_id', user['id'] as int);
    if (user['full_name'] != null) {
      await prefs.setString('user_name', user['full_name'].toString());
    }
    if (user['email'] != null) {
      await prefs.setString('user_email', user['email'].toString());
    }
    if (user['phone_number'] != null) {
      await prefs.setString('user_mobile', user['phone_number'].toString());
    }
    if (user['role'] != null) {
      await prefs.setString('user_role', user['role'].toString());
    }

    final villageId = user['village_id'];
    if (villageId != null && villageId is int) {
      await prefs.setInt('user_village_id', villageId);
    }

    final village = user['village'];
    if (village is Map) {
      if (village['id'] != null && village['id'] is int) {
        await prefs.setInt('user_village_id', village['id'] as int);
      }
      if (village['name'] != null) {
        await prefs.setString('user_village', village['name'].toString());
      }
      if (village['district'] != null) {
        await prefs.setString('user_district', village['district'].toString());
      }
      if (village['taluka'] != null) {
        await prefs.setString('user_taluka', village['taluka'].toString());
      }
    }

    await prefs.setBool('is_logged_in', true);
  }

  /// Retrieve cached user profile
  Future<Map<String, dynamic>?> getCachedUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_name');
    if (name == null) return null;

    final villageId = prefs.getInt('user_village_id');
    return {
      'id': prefs.getInt('user_id'),
      'full_name': name,
      'email': prefs.getString('user_email') ?? '',
      'phone_number': prefs.getString('user_mobile') ?? '',
      'role': prefs.getString('user_role') ?? 'citizen',
      'village_id': villageId,
      'village': {
        'id': villageId,
        'name': prefs.getString('user_village') ?? '',
        'district': prefs.getString('user_district') ?? '',
        'taluka': prefs.getString('user_taluka') ?? '',
      },
    };
  }

  /// Log out and clear stored tokens and profile
  Future<void> logout() async {
    _inMemoryToken = null;
    try {
      await _secureStorage.delete(key: _tokenKey);
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.setBool('is_logged_in', false);
    await prefs.remove('user_id');
    await prefs.remove('user_name');
    await prefs.remove('user_email');
    await prefs.remove('user_mobile');
    await prefs.remove('user_role');
    await prefs.remove('user_village_id');
    await prefs.remove('user_village');
    await prefs.remove('user_district');
    await prefs.remove('user_taluka');
  }
}

class AuthApiException implements Exception {
  final String message;
  final int? statusCode;

  const AuthApiException(
    this.message, {
    this.statusCode,
  });

  @override
  String toString() => message;
}
