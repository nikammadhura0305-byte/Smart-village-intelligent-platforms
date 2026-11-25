import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'auth_api_service.dart';

class OfficerApiService {
  static final OfficerApiService instance = OfficerApiService._internal();
  factory OfficerApiService() => instance;
  OfficerApiService._internal();

  static String get baseUrl => ApiConfig.baseUrl;

  /// First-login mandatory village assignment for village officer
  Future<Map<String, dynamic>> assignVillage({
    required int villageId,
    String? district,
    String? taluka,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/officer/assign-village'),
            headers: headers,
            body: jsonEncode({
              'village_id': villageId,
              if (district != null) 'district': district,
              if (taluka != null) 'taluka': taluka,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
      final msg = decoded is Map
          ? (decoded['detail'] ?? 'Failed to assign village')
          : 'Failed to assign village';
      throw OfficerApiException(msg.toString(),
          statusCode: response.statusCode);
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Village assignment failed: $e');
    }
  }

  // --- Phase 3: Officer Overview & Real Statistics ---
  Future<Map<String, dynamic>> getOfficerOverview() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    try {
      var response = await http
          .get(Uri.parse('$baseUrl/officer/dashboard'), headers: headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 404) {
        response = await http
            .get(Uri.parse('$baseUrl/officer/overview'), headers: headers)
            .timeout(const Duration(seconds: 15));
      }

      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException(
          'Unable to load overview: ${decoded is Map ? (decoded['detail'] ?? response.statusCode) : response.statusCode}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Overview loading error: $e');
    }
  }

  /// Legacy dashboard stats
  Future<Map<String, dynamic>> getDashboard() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/officer/dashboard'), headers: headers)
          .timeout(const Duration(seconds: 15));

      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException(
          'Unable to load dashboard: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Dashboard loading error: $e');
    }
  }

  // --- Complaint Management ---
  Future<List<Map<String, dynamic>>> getComplaints({
    String? status,
    String? category,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final uri = Uri.parse('$baseUrl/officer/complaints').replace(
      queryParameters: {
        if (status != null && status.isNotEmpty && status != 'All')
          'status': status,
        if (category != null && category.isNotEmpty && category != 'All')
          'category': category,
      },
    );

    try {
      final response = await http
          .get(uri, headers: headers)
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
      throw OfficerApiException(
          'Unable to load complaints: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Complaints fetch error: $e');
    }
  }

  Future<Map<String, dynamic>> getComplaintDetail(int complaintId) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/officer/complaints/$complaintId'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 15));

      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException(
          'Unable to load complaint detail: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Complaint detail error: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getPriorityHistory(
    int complaintId, {
    int limit = 50,
    int offset = 0,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final uri =
        Uri.parse('$baseUrl/officer/complaints/$complaintId/priority-history')
            .replace(queryParameters: {'limit': '$limit', 'offset': '$offset'});
    try {
      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
        throw OfficerApiException(
          'Invalid priority history response',
          statusCode: response.statusCode,
        );
      }
      final message = decoded is Map
          ? (decoded['detail'] ?? response.statusCode)
          : response.statusCode;
      throw OfficerApiException(
        'Unable to load priority history: $message',
        statusCode: response.statusCode,
      );
    } on OfficerApiException {
      rethrow;
    } on FormatException catch (error) {
      throw OfficerApiException('Invalid priority history response: $error');
    } on http.ClientException catch (error) {
      throw OfficerApiException('Priority history request failed: $error');
    } on TimeoutException catch (error) {
      throw OfficerApiException('Priority history loading error: $error');
    }
  }

  Future<Map<String, dynamic>> assignDepartment({
    required int complaintId,
    required String department,
    int? officerId,
    DateTime? expectedResolutionDate,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final body = {
      'assigned_department': department.trim(),
      if (officerId != null) 'assigned_officer_id': officerId,
      if (expectedResolutionDate != null)
        'expected_resolution_date': expectedResolutionDate.toIso8601String(),
    };

    try {
      final response = await http
          .patch(
            Uri.parse('$baseUrl/officer/complaints/$complaintId/assignment'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException('Assignment failed: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Assignment error: $e');
    }
  }

  Future<Map<String, dynamic>> updateStatus({
    required int complaintId,
    required String status,
    String? actionNotes,
    String? repairEvidenceUrl,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final body = {
      'status': status,
      if (actionNotes != null && actionNotes.isNotEmpty)
        'action_notes': actionNotes.trim(),
      if (repairEvidenceUrl != null && repairEvidenceUrl.isNotEmpty)
        'repair_evidence_url': repairEvidenceUrl.trim(),
    };

    try {
      final response = await http
          .patch(
            Uri.parse('$baseUrl/officer/complaints/$complaintId/status'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException('Status update failed: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Status update error: $e');
    }
  }

  // --- Phase 4: Document Application Management ---
  Future<List<Map<String, dynamic>>> getDocumentApplications({
    String? status,
    String? search,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final uri = Uri.parse('$baseUrl/documents/officer/applications').replace(
      queryParameters: {
        if (status != null && status.isNotEmpty && status != 'All')
          'status': status,
        if (search != null && search.isNotEmpty) 'search': search,
      },
    );

    try {
      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((i) => Map<String, dynamic>.from(i))
              .toList();
        }
        return [];
      }
      throw OfficerApiException('Unable to load document applications');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Applications load error: $e');
    }
  }

  Future<Map<String, dynamic>> updateDocumentApplicationStatus({
    required int applicationId,
    required String status,
    String? officerRemarks,
    String? rejectionReason,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    headers['Content-Type'] = 'application/json';

    final body = {
      'status': status,
      if (officerRemarks != null) 'officer_remarks': officerRemarks.trim(),
      if (rejectionReason != null) 'rejection_reason': rejectionReason.trim(),
    };

    final response = await http
        .patch(
          Uri.parse(
              '$baseUrl/documents/officer/applications/$applicationId/status'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));

    final dynamic decoded = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return Map<String, dynamic>.from(decoded as Map);
    }
    throw OfficerApiException(decoded['detail'] ?? 'Status update failed');
  }

  // --- Phase 5: Government Certificates & Services Availability ---
  Future<List<Map<String, dynamic>>> getServicesConfig() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final response = await http
        .get(Uri.parse('$baseUrl/officer/services-config'), headers: headers)
        .timeout(const Duration(seconds: 15));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return [];
  }

  Future<void> updateServiceConfig({
    required String serviceId,
    required bool isAvailable,
    String? localInstructions,
    String? officeContact,
    String? rtsDays,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    headers['Content-Type'] = 'application/json';

    final body = {
      'service_id': serviceId,
      'is_available': isAvailable,
      'local_instructions': localInstructions ?? '',
      'office_contact': officeContact ?? '',
      'rts_days': rtsDays ?? '३ ते ५ दिवस',
    };

    await http
        .post(
          Uri.parse('$baseUrl/officer/services-config'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
  }

  // --- Phase 6: Land & Property Records ---
  Future<List<Map<String, dynamic>>> getPropertyRecords({
    String? recordType,
    String? search,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final uri = Uri.parse('$baseUrl/officer/property-records').replace(
      queryParameters: {
        if (recordType != null && recordType.isNotEmpty && recordType != 'All')
          'record_type': recordType,
        if (search != null && search.isNotEmpty) 'search': search,
      },
    );

    final response = await http
        .get(uri, headers: headers)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return [];
  }

  Future<void> createPropertyRecord({
    required String recordType,
    required String propertyNumber,
    required String ownerName,
    required double assessmentAmount,
    required String taxStatus,
    String? notes,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    headers['Content-Type'] = 'application/json';

    final body = {
      'record_type': recordType,
      'property_number': propertyNumber.trim(),
      'owner_name': ownerName.trim(),
      'assessment_amount': assessmentAmount,
      'tax_status': taxStatus,
      'notes': notes ?? '',
    };

    await http
        .post(
          Uri.parse('$baseUrl/officer/property-records'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
  }

  // --- Phase 7: Village Development & Financial Information ---
  Future<List<Map<String, dynamic>>> getDevelopmentPlans() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final response = await http
        .get(Uri.parse('$baseUrl/officer/development-info'), headers: headers)
        .timeout(const Duration(seconds: 15));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return [];
  }

  Future<void> createDevelopmentPlan({
    required String category,
    required String title,
    required String financialYear,
    required double allocatedAmount,
    required double spentAmount,
    required String description,
    required String status,
    required String officialReference,
    bool isPublished = true,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    headers['Content-Type'] = 'application/json';

    final body = {
      'category': category,
      'title': title.trim(),
      'financial_year': financialYear,
      'allocated_amount': allocatedAmount,
      'spent_amount': spentAmount,
      'description': description.trim(),
      'status': status,
      'official_reference': officialReference.trim(),
      'is_published': isPublished,
    };

    await http
        .post(
          Uri.parse('$baseUrl/officer/development-info'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
  }

  // --- Phase 8: Village Profile & Facilities ---
  Future<Map<String, dynamic>> getVillageProfile() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final response = await http
        .get(Uri.parse('$baseUrl/officer/village-profile'), headers: headers)
        .timeout(const Duration(seconds: 15));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    }
    return {};
  }

  Future<void> updateVillageProfile({
    required String population,
    required String households,
    required String farmersCount,
    required String schoolsCount,
    required String anganwadiCount,
    required String drinkingWater,
    required String roadCondition,
    required String sanitationStatus,
    required String electricity,
    required String developmentProjects,
    required String source,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    headers['Content-Type'] = 'application/json';

    final body = {
      'population': population.trim(),
      'households': households.trim(),
      'farmers_count': farmersCount.trim(),
      'schools_count': schoolsCount.trim(),
      'anganwadi_count': anganwadiCount.trim(),
      'drinking_water': drinkingWater.trim(),
      'road_condition': roadCondition.trim(),
      'sanitation_status': sanitationStatus.trim(),
      'electricity': electricity.trim(),
      'development_projects': developmentProjects.trim(),
      'source': source.trim(),
    };

    await http
        .put(
          Uri.parse('$baseUrl/officer/village-profile'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
  }

  // --- Phase 9: Government Schemes & Beneficiaries ---
  Future<List<Map<String, dynamic>>> getOfficerSchemes() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final response = await http
        .get(Uri.parse('$baseUrl/officer/schemes'), headers: headers)
        .timeout(const Duration(seconds: 15));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> getBeneficiaries(
      {String? schemeId}) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final uri = Uri.parse('$baseUrl/officer/beneficiaries').replace(
      queryParameters: {
        if (schemeId != null && schemeId.isNotEmpty && schemeId != 'All')
          'scheme_id': schemeId,
      },
    );

    final response = await http
        .get(uri, headers: headers)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return [];
  }

  Future<void> addBeneficiary({
    required String schemeId,
    required String beneficiaryName,
    required String maskedAadhaar,
    required String maskedPhone,
    required String sanctionYear,
    required String benefitDetails,
    required String status,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    headers['Content-Type'] = 'application/json';

    final body = {
      'scheme_id': schemeId,
      'beneficiary_name': beneficiaryName.trim(),
      'masked_aadhaar': maskedAadhaar.trim(),
      'masked_phone': maskedPhone.trim(),
      'sanction_year': sanctionYear.trim(),
      'benefit_details': benefitDetails.trim(),
      'status': status,
    };

    await http
        .post(
          Uri.parse('$baseUrl/officer/beneficiaries'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
  }

  // --- Phase 10: Announcements & Notifications ---
  Future<List<Map<String, dynamic>>> getAnnouncements() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final response = await http
        .get(Uri.parse('$baseUrl/officer/announcements'), headers: headers)
        .timeout(const Duration(seconds: 15));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return [];
  }

  Future<void> createAnnouncement({
    required String title,
    required String content,
    required String category,
    required String priority,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    headers['Content-Type'] = 'application/json';

    final body = {
      'title': title.trim(),
      'content': content.trim(),
      'category': category,
      'priority': priority,
    };

    await http
        .post(
          Uri.parse('$baseUrl/officer/announcements'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
  }

  // --- Phase 11: Advanced Analytics & Multi-dimensional Intelligence ---
  Future<Map<String, dynamic>> getAdvancedAnalytics({
    String? startDate,
    String? endDate,
    String? category,
    String? status,
    String? department,
    String? area,
    String interval = 'day',
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final uri = Uri.parse('$baseUrl/officer/analytics/advanced').replace(
      queryParameters: {
        if (startDate != null && startDate.isNotEmpty) 'start_date': startDate,
        if (endDate != null && endDate.isNotEmpty) 'end_date': endDate,
        if (category != null && category.isNotEmpty && category != 'All')
          'category': category,
        if (status != null && status.isNotEmpty && status != 'All')
          'status': status,
        if (department != null && department.isNotEmpty && department != 'All')
          'department': department,
        if (area != null && area.isNotEmpty && area != 'All') 'area': area,
        'interval': interval,
      },
    );

    try {
      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException(
          'Unable to load analytics: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Analytics fetch error: $e');
    }
  }

  // --- Phase 12: AI Insights & Predictions ---
  Future<Map<String, dynamic>> getInsights() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/officer/insights'), headers: headers)
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException(
          'Unable to load insights: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Insights fetch error: $e');
    }
  }

  // --- Phase 13: Digital Twin & 9-Domain Asset Registry ---
  Future<Map<String, dynamic>> getDigitalTwin() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/officer/digital-twin'), headers: headers)
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException(
          'Unable to load digital twin: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Digital twin error: $e');
    }
  }

  // --- Phase 14: Officers directory for assignments ---
  Future<List<Map<String, dynamic>>> getOfficers() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/officer/officers'), headers: headers)
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  // --- Phase 15: SLA Escalation & Governance Reports ---
  Future<Map<String, dynamic>> runEscalationCheck() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    try {
      final response = await http
          .post(Uri.parse('$baseUrl/officer/escalations/check'),
              headers: headers)
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException('Escalation check error: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Escalation error: $e');
    }
  }

  Future<Map<String, dynamic>> getGovernanceSummaryReport() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/officer/reports/summary'), headers: headers)
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException(
          'Governance report error: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Report error: $e');
    }
  }

  Future<String> exportComplaintsCsv() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final response = await http
        .get(Uri.parse('$baseUrl/officer/reports/export-complaints-csv'),
            headers: headers)
        .timeout(const Duration(seconds: 20));
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.body;
    }
    throw const OfficerApiException('Failed to export complaints CSV');
  }

  Future<String> exportGovernanceCsv() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final response = await http
        .get(Uri.parse('$baseUrl/officer/reports/export-governance-csv'),
            headers: headers)
        .timeout(const Duration(seconds: 20));
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.body;
    }
    throw const OfficerApiException('Failed to export governance CSV');
  }

  // --- Phase 16: Work Order Actions & AI Override ---
  Future<Map<String, dynamic>> processWorkOrder({
    required int complaintId,
    required String action,
    required String reason,
    String? reassignedDepartment,
    int? reassignedOfficerId,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    headers['Content-Type'] = 'application/json';
    final body = {
      'action': action,
      'reason': reason.trim(),
      if (reassignedDepartment != null && reassignedDepartment.isNotEmpty)
        'reassigned_department': reassignedDepartment.trim(),
      if (reassignedOfficerId != null)
        'reassigned_officer_id': reassignedOfficerId,
    };

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/officer/complaints/$complaintId/work-order'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException('Work order failed: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Work order error: $e');
    }
  }

  Future<Map<String, dynamic>> overrideAiPrediction({
    required int complaintId,
    String? correctedCategory,
    String? correctedSeverity,
    required String overrideReason,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    headers['Content-Type'] = 'application/json';
    final body = {
      if (correctedCategory != null && correctedCategory.isNotEmpty)
        'corrected_category': correctedCategory,
      if (correctedSeverity != null && correctedSeverity.isNotEmpty)
        'corrected_severity': correctedSeverity,
      'override_reason': overrideReason.trim(),
    };

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/officer/complaints/$complaintId/ai-override'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException('AI override failed: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('AI override error: $e');
    }
  }

  // --- Module O: Citizen Participation & Feedback Inbox ---
  Future<List<Map<String, dynamic>>> getCitizenFeedback({String? type}) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final uri = Uri.parse('$baseUrl/officer/feedback').replace(
      queryParameters: {
        if (type != null && type.isNotEmpty && type != 'All') 'type': type,
      },
    );

    try {
      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        return [];
      }
      throw OfficerApiException(
          'Unable to load feedback: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Feedback loading error: $e');
    }
  }

  Future<Map<String, dynamic>> takeFeedbackAction({
    required int feedbackId,
    required String actionNote,
    String status = 'Reviewed',
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    headers['Content-Type'] = 'application/json';
    final body = jsonEncode({
      'action_note': actionNote.trim(),
      'status': status,
    });

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/officer/feedback/$feedbackId/action'),
            headers: headers,
            body: body,
          )
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) return decoded;
      }
      throw OfficerApiException('Feedback action failed: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Feedback action error: $e');
    }
  }

  // --- Module E: Citizen & Beneficiary Directory ---
  Future<List<Map<String, dynamic>>> getVillageCitizens(
      {String? search}) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final uri = Uri.parse('$baseUrl/officer/citizens').replace(
      queryParameters: {
        if (search != null && search.isNotEmpty) 'search': search,
      },
    );

    try {
      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        return [];
      }
      throw OfficerApiException(
          'Unable to load citizens: ${decoded['detail']}');
    } catch (e) {
      if (e is OfficerApiException) rethrow;
      throw OfficerApiException('Citizens directory error: $e');
    }
  }
}

class OfficerApiException implements Exception {
  final String message;
  final int? statusCode;

  const OfficerApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}
