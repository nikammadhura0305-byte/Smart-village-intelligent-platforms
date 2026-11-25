import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'complaint_api_service.dart';

class ComplaintStorage {
  static const String _storageKey = 'gramsaksham_complaints';

  static Future<List<Map<String, dynamic>>> getComplaints() async {
    final prefs = await SharedPreferences.getInstance();
    final savedData = prefs.getString(_storageKey);

    if (savedData == null || savedData.isEmpty) {
      return [];
    }

    try {
      final decoded = jsonDecode(savedData) as List<dynamic>;
      return decoded
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> saveComplaint({
    required String category,
    required String location,
    required String description,
    bool synced = false,
    int? serverId,
  }) async {
    final complaints = await getComplaints();
    final now = DateTime.now();

    final complaint = <String, dynamic>{
      'id': 'GS${now.millisecondsSinceEpoch}',
      'server_id': serverId,
      'category': category,
      'location': location.trim(),
      'description': description.trim(),
      'date': now.toIso8601String(),
      'status': synced ? 'Submitted' : 'Pending Sync',
      'synced': synced,
    };

    complaints.insert(0, complaint);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(complaints));

    return complaint;
  }

  static Future<List<Map<String, dynamic>>> getUnsyncedComplaints() async {
    final complaints = await getComplaints();
    return complaints.where((c) => c['synced'] != true).toList();
  }

  static Future<int> syncPendingComplaints() async {
    final complaints = await getComplaints();
    int syncedCount = 0;

    for (int i = 0; i < complaints.length; i++) {
      if (complaints[i]['synced'] != true) {
        try {
          final desc = complaints[i]['description']?.toString().trim() ?? '';
          final cat = complaints[i]['category']?.toString().trim() ?? 'इतर';
          final fullText = desc.isNotEmpty ? desc : cat;

          final res = await ComplaintApiService.instance.submitComplaint(
            complaintText: fullText,
            exactLocation: complaints[i]['location']?.toString().trim(),
          );
          complaints[i]['synced'] = true;
          complaints[i]['server_id'] = res['complaint_id'] ?? res['id'];
          complaints[i]['status'] = 'Submitted';
          syncedCount++;
        } catch (_) {
          // Keep as unsynced for next sync attempt
        }
      }
    }

    if (syncedCount > 0) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(complaints));
    }

    return syncedCount;
  }
}
