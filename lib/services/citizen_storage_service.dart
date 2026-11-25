import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class CitizenStorageService {
  CitizenStorageService._();
  static final CitizenStorageService instance = CitizenStorageService._();

  static const String _complaintDraftKey = 'gramsaksham_complaint_draft';
  static const String _appDraftsPrefix = 'gramsaksham_app_draft_';
  static const String _favoriteSchemesKey = 'gramsaksham_favorite_schemes';
  static const String _favoriteServicesKey = 'gramsaksham_favorite_services';

  // --- Complaint Drafts ---

  Future<void> saveComplaintDraft(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    data['saved_at'] = DateTime.now().toIso8601String();
    await prefs.setString(_complaintDraftKey, jsonEncode(data));
  }

  Future<Map<String, dynamic>?> getComplaintDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_complaintDraftKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  Future<void> clearComplaintDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_complaintDraftKey);
  }

  // --- Application Drafts ---

  Future<void> saveApplicationDraft(String documentType, Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    data['saved_at'] = DateTime.now().toIso8601String();
    await prefs.setString('$_appDraftsPrefix$documentType', jsonEncode(data));
  }

  Future<Map<String, dynamic>?> getApplicationDraft(String documentType) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_appDraftsPrefix$documentType');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  Future<void> clearApplicationDraft(String documentType) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_appDraftsPrefix$documentType');
  }

  Future<List<Map<String, dynamic>>> listAllApplicationDrafts() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((k) => k.startsWith(_appDraftsPrefix));
    final List<Map<String, dynamic>> drafts = [];
    for (final k in keys) {
      final raw = prefs.getString(k);
      if (raw != null) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            drafts.add(decoded);
          }
        } catch (_) {}
      }
    }
    return drafts;
  }

  // --- Favorite Schemes ---

  Future<List<String>> getFavoriteSchemeIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_favoriteSchemesKey) ?? [];
  }

  Future<bool> isSchemeFavorite(String schemeId) async {
    final list = await getFavoriteSchemeIds();
    return list.contains(schemeId);
  }

  Future<bool> toggleFavoriteScheme(String schemeId) async {
    final prefs = await SharedPreferences.getInstance();
    final list = (prefs.getStringList(_favoriteSchemesKey) ?? []).toList();
    bool isNowFav;
    if (list.contains(schemeId)) {
      list.remove(schemeId);
      isNowFav = false;
    } else {
      list.add(schemeId);
      isNowFav = true;
    }
    await prefs.setStringList(_favoriteSchemesKey, list);
    return isNowFav;
  }

  // --- Favorite Services ---

  Future<List<String>> getFavoriteServiceIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_favoriteServicesKey) ?? [];
  }

  Future<bool> isServiceFavorite(String serviceId) async {
    final list = await getFavoriteServiceIds();
    return list.contains(serviceId);
  }

  Future<bool> toggleFavoriteService(String serviceId) async {
    final prefs = await SharedPreferences.getInstance();
    final list = (prefs.getStringList(_favoriteServicesKey) ?? []).toList();
    bool isNowFav;
    if (list.contains(serviceId)) {
      list.remove(serviceId);
      isNowFav = false;
    } else {
      list.add(serviceId);
      isNowFav = true;
    }
    await prefs.setStringList(_favoriteServicesKey, list);
    return isNowFav;
  }
}
