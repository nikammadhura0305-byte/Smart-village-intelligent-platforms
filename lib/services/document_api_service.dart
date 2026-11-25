import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../language/app_language.dart';
import 'api_config.dart';
import 'auth_api_service.dart';

class DocumentServiceItem {
  final String id;
  final String category; // 'certificates' or 'property'
  final String title;
  final String titleEn;
  final String titleMr;
  final String titleHi;
  final String department;
  final String issuingAuthority;
  final String description;
  final String purpose;
  final String? legalClarification;
  final List<String> eligibility;
  final List<String> benefits;
  final List<String> mandatoryDocuments;
  final List<String> optionalDocuments;
  final List<String> procedure;
  final bool physicalVerificationRequired;
  final String availabilityClassification;
  final String govtFee;
  final String processingDays;
  final String officialPortalUrl;
  final bool canApply;

  const DocumentServiceItem({
    required this.id,
    this.category = 'certificates',
    required this.title,
    required this.titleEn,
    required this.titleMr,
    this.titleHi = '',
    required this.department,
    this.issuingAuthority = 'ग्रामपंचायत कार्यालय',
    required this.description,
    this.purpose = '',
    this.legalClarification,
    required this.eligibility,
    required this.benefits,
    required this.mandatoryDocuments,
    required this.optionalDocuments,
    required this.procedure,
    this.physicalVerificationRequired = false,
    this.availabilityClassification = 'Issued by Gram Panchayat',
    required this.govtFee,
    required this.processingDays,
    required this.officialPortalUrl,
    this.canApply = true,
  });

  String get localizedTitle {
    if (title.isNotEmpty) return title;
    final lang = AppLanguage.instance.locale.languageCode;
    if (lang == 'en' && titleEn.isNotEmpty) return titleEn;
    if (lang == 'hi' && titleHi.isNotEmpty) return titleHi;
    return titleMr;
  }

  factory DocumentServiceItem.fromJson(Map<String, dynamic> json) {
    return DocumentServiceItem(
      id: json['id']?.toString() ?? '',
      category: json['category']?.toString() ?? 'certificates',
      title: json['title']?.toString() ?? '',
      titleEn: json['title_en']?.toString() ?? '',
      titleMr: json['title_mr']?.toString() ?? '',
      titleHi: json['title_hi']?.toString() ?? '',
      department: json['department']?.toString() ?? 'ग्रामपंचायत प्रशासन',
      issuingAuthority: json['issuing_authority']?.toString() ??
          'ग्रामसेवक / ग्रामविकास अधिकारी',
      description: json['description']?.toString() ?? '',
      purpose: json['purpose']?.toString() ?? '',
      legalClarification: json['legal_clarification']?.toString(),
      eligibility: List<String>.from(json['eligibility'] ?? []),
      benefits: List<String>.from(json['benefits'] ?? []),
      mandatoryDocuments: List<String>.from(json['mandatory_documents'] ?? []),
      optionalDocuments: List<String>.from(json['optional_documents'] ?? []),
      procedure: List<String>.from(json['procedure'] ?? []),
      physicalVerificationRequired:
          json['physical_verification_required'] == true,
      availabilityClassification:
          json['availability_classification']?.toString() ??
              'Issued by Gram Panchayat',
      govtFee: json['govt_fee']?.toString() ?? '₹२०',
      processingDays:
          json['processing_days']?.toString() ?? '३ ते ५ कामाचे दिवस',
      officialPortalUrl: json['official_portal_url']?.toString() ??
          'https://aaplesarkar.mahaonline.gov.in',
      canApply: json['can_apply'] != false,
    );
  }
}

class VillageDevelopmentItem {
  final String id;
  final String category;
  final String title;
  final String titleEn;
  final String titleMr;
  final String titleHi;
  final String reportingYear;
  final String description;
  final String source;
  final String status;
  final bool isDigitallyAvailable;
  final String officialUrl;
  final String summary;

  const VillageDevelopmentItem({
    required this.id,
    this.category = 'development',
    required this.title,
    required this.titleEn,
    required this.titleMr,
    this.titleHi = '',
    required this.reportingYear,
    required this.description,
    required this.source,
    required this.status,
    required this.isDigitallyAvailable,
    required this.officialUrl,
    required this.summary,
  });

  String get localizedTitle {
    if (title.isNotEmpty) return title;
    final lang = AppLanguage.instance.locale.languageCode;
    if (lang == 'en' && titleEn.isNotEmpty) return titleEn;
    if (lang == 'hi' && titleHi.isNotEmpty) return titleHi;
    return titleMr;
  }

  factory VillageDevelopmentItem.fromJson(Map<String, dynamic> json) {
    return VillageDevelopmentItem(
      id: json['id']?.toString() ?? '',
      category: json['category']?.toString() ?? 'development',
      title: json['title']?.toString() ?? '',
      titleEn: json['title_en']?.toString() ?? '',
      titleMr: json['title_mr']?.toString() ?? '',
      titleHi: json['title_hi']?.toString() ?? '',
      reportingYear: json['reporting_year']?.toString() ?? '२०२४-२०२५',
      description: json['description']?.toString() ?? '',
      source: json['source']?.toString() ?? 'ग्रामपंचायत दप्तर',
      status: json['status']?.toString() ?? 'मंजूर',
      isDigitallyAvailable: json['is_digitally_available'] == true,
      officialUrl:
          json['official_url']?.toString() ?? 'https://egramswaraj.gov.in',
      summary: json['summary']?.toString() ?? '',
    );
  }
}

class GovernmentSchemeItem {
  final String id;
  final String category;
  final String title;
  final String titleEn;
  final String titleMr;
  final String titleHi;
  final String department;
  final String implementingAuthority;
  final String description;
  final String benefits;
  final List<String> eligibility;
  final List<String> mandatoryDocuments;
  final List<String> procedure;
  final String officialPortalUrl;
  final String source;
  final String lastUpdated;
  final String? privacyNote;

  const GovernmentSchemeItem({
    required this.id,
    this.category = 'schemes',
    required this.title,
    required this.titleEn,
    required this.titleMr,
    this.titleHi = '',
    required this.department,
    required this.implementingAuthority,
    required this.description,
    required this.benefits,
    required this.eligibility,
    required this.mandatoryDocuments,
    required this.procedure,
    required this.officialPortalUrl,
    required this.source,
    required this.lastUpdated,
    this.privacyNote,
  });

  String get localizedTitle {
    if (title.isNotEmpty) return title;
    final lang = AppLanguage.instance.locale.languageCode;
    if (lang == 'en' && titleEn.isNotEmpty) return titleEn;
    if (lang == 'hi' && titleHi.isNotEmpty) return titleHi;
    return titleMr;
  }

  factory GovernmentSchemeItem.fromJson(Map<String, dynamic> json) {
    return GovernmentSchemeItem(
      id: json['id']?.toString() ?? '',
      category: json['category']?.toString() ?? 'schemes',
      title: json['title']?.toString() ?? '',
      titleEn: json['title_en']?.toString() ?? '',
      titleMr: json['title_mr']?.toString() ?? '',
      titleHi: json['title_hi']?.toString() ?? '',
      department: json['department']?.toString() ?? 'ग्रामीण विकास मंत्रालय',
      implementingAuthority: json['implementing_authority']?.toString() ??
          'ग्रामपंचायत व पंचायत समिती',
      description: json['description']?.toString() ?? '',
      benefits: json['benefits']?.toString() ?? '',
      eligibility: List<String>.from(json['eligibility'] ?? []),
      mandatoryDocuments: List<String>.from(json['mandatory_documents'] ?? []),
      procedure: List<String>.from(json['procedure'] ?? []),
      officialPortalUrl: json['official_portal_url']?.toString() ??
          'https://egramswaraj.gov.in',
      source: json['source']?.toString() ?? 'महाराष्ट्र शासन',
      lastUpdated: json['last_updated']?.toString() ?? '२०२४-२०२५',
      privacyNote: json['privacy_note']?.toString(),
    );
  }
}

class VillageProfileData {
  final String villageName;
  final String district;
  final String taluka;
  final String state;
  final String population;
  final String households;
  final String farmersCount;
  final String schoolsCount;
  final String anganwadiCount;
  final String drinkingWater;
  final String roadCondition;
  final String sanitationStatus;
  final String electricity;
  final String developmentProjects;
  final String source;
  final String lastUpdated;

  const VillageProfileData({
    required this.villageName,
    required this.district,
    required this.taluka,
    required this.state,
    required this.population,
    required this.households,
    required this.farmersCount,
    required this.schoolsCount,
    required this.anganwadiCount,
    required this.drinkingWater,
    required this.roadCondition,
    required this.sanitationStatus,
    required this.electricity,
    required this.developmentProjects,
    required this.source,
    required this.lastUpdated,
  });

  factory VillageProfileData.fromJson(Map<String, dynamic> json) {
    return VillageProfileData(
      villageName:
          json['village_name']?.toString() ?? 'ग्रामपंचायत कार्यक्षेत्र',
      district: json['district']?.toString() ?? 'महाराष्ट्र',
      taluka: json['taluka']?.toString() ?? '',
      state: json['state']?.toString() ?? 'Maharashtra',
      population: json['population']?.toString() ?? '२,४५० (अंदाजे)',
      households: json['households']?.toString() ?? '४८०',
      farmersCount: json['farmers_count']?.toString() ?? '३१०',
      schoolsCount:
          json['schools_count']?.toString() ?? '२ (प्राथमिक व माध्यमिक)',
      anganwadiCount: json['anganwadi_count']?.toString() ?? '२ केंद्रे',
      drinkingWater:
          json['drinking_water']?.toString() ?? 'जल जीवन मिशन नळ योजना',
      roadCondition: json['road_condition']?.toString() ??
          '८५% पक्के डांबरी व काँक्रीट रस्ते',
      sanitationStatus:
          json['sanitation_status']?.toString() ?? '१००% वैयक्तिक शौचालय (ODF)',
      electricity:
          json['electricity']?.toString() ?? '२४ तास महावितरण वीज + सौर पथदिवे',
      developmentProjects: json['development_projects']?.toString() ??
          'नवीन समाज मंदिर व रस्ते काँक्रीटीकरण चालू',
      source:
          json['source']?.toString() ?? 'ग्रामपंचायत दप्तर व संगणकीकृत नोंद',
      lastUpdated: json['last_updated']?.toString() ?? 'जानेवारी २०२५',
    );
  }
}

class DocumentApplicationRecord {
  final int id;
  final String applicationNumber;
  final String documentType;
  final String documentTitle;
  final String applicantName;
  final String phoneNumber;
  final String? email;
  final Map<String, dynamic> details;
  final String status;
  final String officialPortalUrl;
  final String? officerRemarks;
  final String? rejectionReason;
  final DateTime createdAt;
  final List<Map<String, dynamic>> attachments;

  const DocumentApplicationRecord({
    required this.id,
    required this.applicationNumber,
    required this.documentType,
    required this.documentTitle,
    required this.applicantName,
    required this.phoneNumber,
    this.email,
    required this.details,
    required this.status,
    required this.officialPortalUrl,
    this.officerRemarks,
    this.rejectionReason,
    required this.createdAt,
    required this.attachments,
  });

  factory DocumentApplicationRecord.fromJson(Map<String, dynamic> json) {
    return DocumentApplicationRecord(
      id: json['id'] as int? ?? 0,
      applicationNumber: json['application_number']?.toString() ?? '',
      documentType: json['document_type']?.toString() ?? '',
      documentTitle: json['document_title']?.toString() ?? '',
      applicantName: json['applicant_name']?.toString() ?? '',
      phoneNumber: json['phone_number']?.toString() ?? '',
      email: json['email']?.toString(),
      details: json['details'] is Map<String, dynamic>
          ? json['details'] as Map<String, dynamic>
          : {},
      status: json['status']?.toString() ?? 'Submitted',
      officialPortalUrl: json['official_portal_url']?.toString() ??
          'https://aaplesarkar.mahaonline.gov.in',
      officerRemarks: json['officer_remarks']?.toString(),
      rejectionReason: json['rejection_reason']?.toString(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      attachments: (json['attachments'] as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
    );
  }
}

class DocumentApiService {
  static final DocumentApiService instance = DocumentApiService._();
  DocumentApiService._();

  String get _currentLang => AppLanguage.instance.locale.languageCode;

  static VillageProfileData get fallbackVillageProfile =>
      instance._getFallbackVillageProfile(instance._currentLang);

  // --- API Methods ---

  Future<List<DocumentServiceItem>> getDocumentServices({
    String? category,
    String? lang,
  }) async {
    final language = lang ?? _currentLang;
    try {
      final queryParams = <String, String>{'lang': language};
      if (category != null && category.isNotEmpty) {
        queryParams['category'] = category;
      }
      final uri = Uri.parse('${ApiConfig.baseUrl}/documents/services')
          .replace(queryParameters: queryParams);

      final response = await http.get(uri, headers: {
        'Accept': 'application/json'
      }).timeout(const Duration(seconds: 10));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final List<dynamic> list = jsonDecode(response.body);
        return list
            .map((e) => DocumentServiceItem.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('Document services API notice: $e');
    }

    return _getFallbackServices(language, category);
  }

  Future<List<VillageDevelopmentItem>> getDevelopmentInfo(
      {String? lang}) async {
    final language = lang ?? _currentLang;
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/documents/development-info')
          .replace(queryParameters: {'lang': language});

      final response = await http.get(uri, headers: {
        'Accept': 'application/json'
      }).timeout(const Duration(seconds: 10));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final List<dynamic> list = jsonDecode(response.body);
        return list
            .map((e) =>
                VillageDevelopmentItem.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('Development info API notice: $e');
    }

    return _getFallbackDevelopmentInfo(language);
  }

  Future<List<GovernmentSchemeItem>> getSchemes({String? lang}) async {
    final language = lang ?? _currentLang;
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/documents/schemes')
          .replace(queryParameters: {'lang': language});

      final response = await http.get(uri, headers: {
        'Accept': 'application/json'
      }).timeout(const Duration(seconds: 10));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final List<dynamic> list = jsonDecode(response.body);
        return list
            .map(
                (e) => GovernmentSchemeItem.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('Schemes API notice: $e');
    }

    return _getFallbackSchemes(language);
  }

  Future<VillageProfileData> getVillageProfile({String? lang}) async {
    final language = lang ?? _currentLang;
    try {
      final headers = await AuthApiService.instance.getAuthHeaders();
      final uri = Uri.parse('${ApiConfig.baseUrl}/documents/village-profile')
          .replace(queryParameters: {'lang': language});

      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return VillageProfileData.fromJson(data);
      }
    } catch (e) {
      debugPrint('Village profile API notice: $e');
    }

    return _getFallbackVillageProfile(language);
  }

  Future<DocumentApplicationRecord> applyForDocument({
    required String documentType,
    required String documentTitle,
    required String applicantName,
    required String phoneNumber,
    String? email,
    required Map<String, dynamic> details,
    required List<Map<String, String>> attachments,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    headers['Content-Type'] = 'application/json';

    final body = jsonEncode({
      'document_type': documentType,
      'document_title': documentTitle,
      'applicant_name': applicantName,
      'phone_number': phoneNumber,
      if (email != null && email.isNotEmpty) 'email': email,
      'details': details,
      'attachments': attachments,
    });

    final response = await http
        .post(
          Uri.parse('${ApiConfig.baseUrl}/documents/apply'),
          headers: headers,
          body: body,
        )
        .timeout(const Duration(seconds: 25));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      return DocumentApplicationRecord.fromJson(
          decoded as Map<String, dynamic>);
    }

    String message = 'Application submission failed. Please try again.';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      }
    } catch (_) {}
    throw Exception(message);
  }

  Future<List<DocumentApplicationRecord>> getMyApplications() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final response = await http
        .get(
          Uri.parse('${ApiConfig.baseUrl}/documents/my-applications'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final List<dynamic> list = jsonDecode(response.body);
      return list
          .map((e) =>
              DocumentApplicationRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  Future<List<DocumentApplicationRecord>> getOfficerApplications() async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final response = await http
        .get(
          Uri.parse('${ApiConfig.baseUrl}/documents/officer/applications'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final List<dynamic> list = jsonDecode(response.body);
      return list
          .map((e) =>
              DocumentApplicationRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final decoded = jsonDecode(response.body);
    final detail = decoded is Map ? decoded['detail'] : null;
    throw Exception(
      detail?.toString() ??
          'Unable to load document applications (${response.statusCode}).',
    );
  }

  Future<DocumentApplicationRecord> updateApplicationStatus({
    required int applicationId,
    required String status,
    String? officerRemarks,
    String? rejectionReason,
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    final body = jsonEncode({
      'status': status,
      if (officerRemarks != null) 'officer_remarks': officerRemarks,
      if (rejectionReason != null) 'rejection_reason': rejectionReason,
    });

    final response = await http
        .post(
          Uri.parse(
              '${ApiConfig.baseUrl}/documents/officer/applications/$applicationId/status'),
          headers: headers,
          body: body,
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      return DocumentApplicationRecord.fromJson(
          decoded as Map<String, dynamic>);
    }

    String message = 'Failed to update application status.';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      }
    } catch (_) {}
    throw Exception(message);
  }

  Future<DocumentApplicationRecord> uploadCompletedDocument({
    required int applicationId,
    required String fileName,
    required String contentBase64,
    String mimeType = 'application/pdf',
    String documentTag = 'completed_document',
  }) async {
    final headers = await AuthApiService.instance.getAuthHeaders();
    headers['Content-Type'] = 'application/json';

    final body = jsonEncode({
      'file_name': fileName,
      'content_base64': contentBase64,
      'mime_type': mimeType,
      'document_tag': documentTag,
    });

    final response = await http
        .post(
          Uri.parse(
              '${ApiConfig.baseUrl}/documents/officer/applications/$applicationId/upload'),
          headers: headers,
          body: body,
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      return DocumentApplicationRecord.fromJson(
          decoded as Map<String, dynamic>);
    }

    String message = 'Failed to upload document.';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      }
    } catch (_) {}
    throw Exception(message);
  }

  // --- Multilingual Local Fallbacks ---

  List<DocumentServiceItem> _getFallbackServices(
      String lang, String? category) {
    final isEn = lang == 'en';
    final isHi = lang == 'hi';

    final all = [
      DocumentServiceItem(
        id: 'birth_certificate',
        category: 'certificates',
        title: isEn
            ? 'Birth Certificate'
            : (isHi ? 'जन्म प्रमाण पत्र' : 'जन्म प्रमाणपत्र'),
        titleEn: 'Birth Certificate',
        titleMr: 'जन्म प्रमाणपत्र',
        titleHi: 'जन्म प्रमाण पत्र',
        department: isEn
            ? 'Gram Panchayat (Health & Vital Statistics Department)'
            : (isHi
                ? 'ग्राम पंचायत (स्वास्थ्य एवं जन्म-मृत्यु पंजीकरण विभाग)'
                : 'ग्रामपंचायत (आरोग्य व जन्म-मृत्यू नोंद विभाग)'),
        issuingAuthority: isEn
            ? 'Gramsevak & Registrar (Births & Deaths)'
            : (isHi
                ? 'ग्रामसेवक एवं निबंधक (जन्म-मृत्यु)'
                : 'ग्रामसेवक तथा निबंधक (जन्म-मृत्यू)'),
        description: isEn
            ? 'Official Gram Panchayat registration and certificate for births occurring within village jurisdiction.'
            : (isHi
                ? 'गांव के कार्यक्षेत्र में हुए जन्म का आधिकारिक ग्राम पंचायत पंजीकरण एवं प्रमाण पत्र।'
                : 'गावाच्या कार्यक्षेत्रात झालेल्या जन्माची अधिकृत ग्रामपंचायत नोंद व प्रमाणपत्र.'),
        purpose: isEn
            ? 'For school admission, Aadhaar card, passport, and official proof of age.'
            : (isHi
                ? 'स्कूल प्रवेश, आधार कार्ड, पासपोर्ट और आयु प्रमाण के लिए।'
                : 'शालेय प्रवेश, आधार कार्ड, पासपोर्ट आणि वयाच्या पुराव्यासाठी.'),
        eligibility: isEn
            ? [
                'Birth must have occurred within the geographical limits of the village.',
                'Birth must be registered within prescribed timeline.'
              ]
            : (isHi
                ? [
                    'जन्म गांव की भौगोलिक सीमा के भीतर हुआ होना चाहिए।',
                    'जन्म का पंजीकरण निर्धारित अवधि में किया गया हो।'
                  ]
                : [
                    'गावाच्या भौगोलिक हद्दीत जन्म झालेला असावा.',
                    'जन्माची नोंद ग्रामपंचायत दप्तरी २१ दिवसांच्या आत किंवा विहित मुदतीत केलेली असावी.'
                  ]),
        benefits: isEn
            ? [
                'Primary official proof of age and identity for government and legal purposes.'
              ]
            : (isHi
                ? ['सरकारी एवं कानूनी कार्यों के लिए आयु का प्राथमिक प्रमाण।']
                : ['शासकीय व कायदेशीर कामांसाठी वयाचा प्राथमिक पुरावा.']),
        mandatoryDocuments: isEn
            ? [
                "Parents' Aadhaar Cards",
                'Hospital Birth Report or Discharge Card'
              ]
            : (isHi
                ? [
                    'माता-पिता का आधार कार्ड',
                    'अस्पताल की जन्म रिपोर्ट या डिस्चार्ज कार्ड'
                  ]
                : [
                    'पालकांचे आधार कार्ड',
                    'दवाखान्याचा जन्म अहवाल किंवा डिस्चार्ज कार्ड'
                  ]),
        optionalDocuments: isEn
            ? ['Anganwadi / ASHA Worker Report (if born at home)']
            : (isHi
                ? ['घर पर जन्म होने पर आंगनवाड़ी / आशा कार्यकर्ता रिपोर्ट']
                : ['घरी जन्म झाल्यास अंगणवाडी / आशा सेविका अहवाल']),
        procedure: isEn
            ? [
                '1. Submit details of birth (date, time, gender, parents\' names).',
                '2. Attach hospital birth certificate.',
                '3. Certificate is issued following verification.'
              ]
            : (isHi
                ? [
                    '१. जन्म का विवरण दर्ज करें।',
                    '२. अस्पताल रिपोर्ट संलग्न करें।',
                    '३. सत्यापन के बाद प्रमाण पत्र जारी किया जाता है।'
                  ]
                : [
                    '१. जन्माचा तपशील भरावा.',
                    '२. दवाखाना नोंद अहवाल जोडावा.',
                    '३. ग्रामसेवक पडताळणीनंतर दाखला निर्गमित केला जातो.'
                  ]),
        availabilityClassification: isEn
            ? 'Issued by Gram Panchayat'
            : (isHi ? 'ग्राम पंचायत द्वारा जारी' : 'ग्रामपंचायतीकडून निर्गमित'),
        govtFee: isEn ? '₹20 to ₹33' : (isHi ? '₹२० से ₹३३' : '₹२० ते ₹३३'),
        processingDays: isEn
            ? '5 to 7 working days'
            : (isHi ? '५ से ७ कार्य दिवस' : '५ ते ७ कामाचे दिवस'),
        officialPortalUrl: 'https://crsorgi.gov.in',
      ),
      DocumentServiceItem(
        id: 'death_certificate',
        category: 'certificates',
        title: isEn
            ? 'Death Certificate'
            : (isHi ? 'मृत्यु प्रमाण पत्र' : 'मृत्यू प्रमाणपत्र'),
        titleEn: 'Death Certificate',
        titleMr: 'मृत्यू प्रमाणपत्र',
        titleHi: 'मृत्यु प्रमाण पत्र',
        department: isEn
            ? 'Gram Panchayat (Health & Vital Statistics Department)'
            : (isHi
                ? 'ग्राम पंचायत (स्वास्थ्य एवं जन्म-मृत्यु पंजीकरण विभाग)'
                : 'ग्रामपंचायत (आरोग्य व जन्म-मृत्यू नोंद विभाग)'),
        issuingAuthority: isEn
            ? 'Gramsevak & Registrar (Births & Deaths)'
            : (isHi
                ? 'ग्रामसेवक एवं निबंधक (जन्म-मृत्यु)'
                : 'ग्रामसेवक तथा निबंधक (जन्म-मृत्यू)'),
        description: isEn
            ? 'Official Gram Panchayat record and certificate for deaths occurring within village jurisdiction.'
            : (isHi
                ? 'व्यक्ति की मृत्यु का ग्राम पंचायत कार्यालय में आधिकारिक पंजीकरण एवं प्रमाण पत्र।'
                : 'व्यक्तीच्या मृत्यूबद्दल ग्रामपंचायत दप्तरी अधिकृत नोंद व प्रमाणपत्र.'),
        purpose: isEn
            ? 'For legal heir registration, bank accounts, insurance claims, pension, and property transfer.'
            : (isHi
                ? 'उत्तराधिकार पंजीकरण, बैंक खाते, बीमा दावा, पेंशन और संपत्ति हस्तांतरण के लिए।'
                : 'वारस नोंद, बँक खाती व विमा क्लेम, पेन्शन आणि संपत्ती हस्तांतरणासाठी.'),
        eligibility: isEn
            ? [
                'Death must have occurred within the geographical limits of the village.'
              ]
            : (isHi
                ? ['मृत्यु गांव की भौगोलिक सीमा के भीतर हुई होनी चाहिए।']
                : ['गावाच्या भौगोलिक हद्दीत मृत्यू झालेला असावा.']),
        benefits: isEn
            ? [
                'Mandatory for succession rights, insurance settlements, and property inheritance.'
              ]
            : (isHi
                ? [
                    'उत्तराधिकार अधिकार और संपत्ति के कानूनी हस्तांतरण हेतु अनिवार्य।'
                  ]
                : ['वारस हक्क आणि मालमत्ता कायदेशीर हस्तांतरणासाठी अनिवार्य.']),
        mandatoryDocuments: isEn
            ? [
                'Deceased person\'s Aadhaar Card / ID',
                'Medical Death Certificate or Crematorium Receipt',
                'Applicant ID Card'
              ]
            : (isHi
                ? [
                    'मृतक का आधार कार्ड',
                    'चिकित्सा मृत्यु प्रमाण पत्र या श्मशान पावती',
                    'आवेदक का पहचान पत्र'
                  ]
                : [
                    'मयत व्यक्तीचे आधार कार्ड',
                    'वैद्यकीय मृत्यू दाखला किंवा स्मशानभूमी पावती',
                    'अर्जदाराचे ओळखपत्र'
                  ]),
        optionalDocuments: isEn
            ? ['Ration Card Copy']
            : (isHi ? ['राशन कार्ड की प्रति'] : ['रेशन कार्ड प्रत']),
        procedure: isEn
            ? [
                '1. Submit details of death.',
                '2. Attach crematorium receipt.',
                '3. Certificate issued after verification.'
              ]
            : (isHi
                ? [
                    '१. मृत्यु का विवरण भरें।',
                    '२. श्मशान पावती संलग्न करें।',
                    '३. सत्यापन उपरांत प्रमाण पत्र जारी होता है।'
                  ]
                : [
                    '१. मृत्यूची माहिती भरा.',
                    '२. स्मशानभूमी पावती जोडा.',
                    '३. तपासणीनंतर दाखला जारी केला जातो.'
                  ]),
        availabilityClassification: isEn
            ? 'Issued by Gram Panchayat'
            : (isHi ? 'ग्राम पंचायत द्वारा जारी' : 'ग्रामपंचायतीकडून निर्गमित'),
        govtFee: isEn ? '₹20 to ₹33' : (isHi ? '₹२० से ₹३३' : '₹२० ते ₹३३'),
        processingDays: isEn
            ? '5 to 7 working days'
            : (isHi ? '५ से ७ कार्य दिवस' : '५ ते ७ कामाचे दिवस'),
        officialPortalUrl: 'https://crsorgi.gov.in',
      ),
      DocumentServiceItem(
        id: 'residence_certificate',
        category: 'certificates',
        title: isEn
            ? 'Residence Certificate (Gram Panchayat)'
            : (isHi
                ? 'निवास प्रमाण पत्र (ग्राम पंचायत)'
                : 'रहिवासी दाखला (ग्रामपंचायत)'),
        titleEn: 'Residence Certificate (Gram Panchayat)',
        titleMr: 'रहिवासी दाखला (ग्रामपंचायत)',
        titleHi: 'निवास प्रमाण पत्र (ग्राम पंचायत)',
        department: isEn
            ? 'Gram Panchayat Administration'
            : (isHi ? 'ग्राम पंचायत प्रशासन' : 'ग्रामपंचायत प्रशासन'),
        issuingAuthority: isEn
            ? 'Sarpanch / VDO / Gramsevak'
            : (isHi
                ? 'सरपंच / ग्राम विकास अधिकारी / ग्रामसेवक'
                : 'सरपंच / ग्रामविकास अधिकारी / ग्रामसेवक'),
        description: isEn
            ? 'Local Gram Panchayat certificate verifying that the citizen resides in the specified village.'
            : (isHi
                ? 'नागरिक संबंधित गांव में वास्तविक रूप से निवास करने के संबंध में ग्राम पंचायत का स्थानीय प्रमाण पत्र।'
                : 'नागरिक संबंधित गावात प्रत्यक्ष वास्तव्यास असल्याबाबत ग्रामपंचायतीचा स्थानिक दाखला.'),
        purpose: isEn
            ? 'For local school admission, bank account opening, local welfare schemes, and address verification.'
            : (isHi
                ? 'स्थानीय स्कूल, बैंक खाता, स्थानीय योजनाओं और पहचान सत्यापन के लिए।'
                : 'स्थानिक शाळा, बँक खाते, स्थानिक योजना व ओळख पडताळणीसाठी.'),
        eligibility: isEn
            ? ['Applicant must be a bona fide resident of the village.']
            : (isHi
                ? ['आवेदक संबंधित गांव में वास्तविक रूप से निवासरत होना चाहिए।']
                : ['अर्जदार संबंधित गावात प्रत्यक्ष वास्तव्यास असावा.']),
        benefits: isEn
            ? [
                'Immediate proof of local residency for community and administrative requirements.'
              ]
            : (isHi
                ? ['स्थानीय निवास का त्वरित आधिकारिक प्रमाण।']
                : ['स्थानिक रहिवासाचा त्वरित स्थानिक पुरावा.']),
        mandatoryDocuments: isEn
            ? ['Aadhaar Card', 'Electricity Bill or Property Tax Receipt']
            : (isHi
                ? ['आधार कार्ड', 'बिजली बिल या ग्राम पंचायत घर कर पावती']
                : ['आधार कार्ड', 'लाईट बिल किंवा ग्रामपंचायत घरपट्टी पावती']),
        optionalDocuments: isEn
            ? ['Ration Card Copy']
            : (isHi ? ['राशन कार्ड की प्रति'] : ['रेशन कार्ड प्रत']),
        procedure: isEn
            ? [
                '1. Submit residential address and stay period.',
                '2. Attach address and identity proof.',
                '3. Certificate issued by Gramsevak.'
              ]
            : (isHi
                ? [
                    '१. निवास का पता और अवधि दर्ज करें।',
                    '२. पते का प्रमाण संलग्न करें।',
                    '३. ग्रामसेवक के हस्ताक्षर से प्रमाण पत्र जारी किया जाता है।'
                  ]
                : [
                    '१. वास्तव्याचा पत्ता व कालावधी नमूद करा.',
                    '२. पत्त्याचा पुरावा जोडा.',
                    '३. ग्रामसेवक स्वाक्षरीने दाखला दिला जातो.'
                  ]),
        availabilityClassification: isEn
            ? 'Issued by Gram Panchayat'
            : (isHi ? 'ग्राम पंचायत द्वारा जारी' : 'ग्रामपंचायतीकडून निर्गमित'),
        govtFee: isEn ? '₹10 to ₹20' : (isHi ? '₹१० से ₹२०' : '₹१० ते ₹२०'),
        processingDays: isEn
            ? '2 to 3 working days'
            : (isHi ? '२ से ३ कार्य दिवस' : '२ ते ३ कामाचे दिवस'),
        officialPortalUrl: 'https://aaplesarkar.mahaonline.gov.in',
      ),
      DocumentServiceItem(
        id: 'form_8_extract',
        category: 'property',
        title: isEn
            ? 'Property Register Extract – Form 8 (Namuna 8)'
            : (isHi
                ? 'प्रारूप ८ - संपत्ति कर निर्धारण पंजी नकल'
                : 'नमुना ८ - मालमत्ता कर निर्धारण नोंदवही उतारा'),
        titleEn: 'Property Register Extract – Form 8 (Namuna 8)',
        titleMr: 'नमुना ८ - मालमत्ता कर निर्धारण नोंदवही उतारा',
        titleHi: 'प्रारूप ८ - संपत्ति कर निर्धारण पंजी नकल',
        department: isEn
            ? 'Gram Panchayat Tax & Property Records'
            : (isHi
                ? 'ग्राम पंचायत कर एवं संपत्ति रिकॉर्ड'
                : 'ग्रामपंचायत कर व मिळकत दप्तर'),
        issuingAuthority: isEn
            ? 'Village Development Officer / Gramsevak'
            : (isHi
                ? 'ग्राम विकास अधिकारी / ग्रामसेवक'
                : 'ग्रामविकास अधिकारी / ग्रामसेवक'),
        description: isEn
            ? 'Assessment register extract of property and house tax under Maharashtra Village Panchayats Tax and Fees Rules (Form 8).'
            : (isHi
                ? 'महाराष्ट्र ग्राम पंचायत कर एवं शुल्क नियमावली के अंतर्गत संपत्ति कर निर्धारण पंजी नकल (प्रारूप ८)।'
                : 'महाराष्ट्र ग्रामपंचायत कर आणि फी नियम अन्वये मिळकत कर आकारणी नोंदवही उतारा (नमुना ८).'),
        purpose: isEn
            ? 'Reference for local property tax payments, building plans, and civic transactions.'
            : (isHi
                ? 'स्थानीय संपत्ति कर भुगतान, निर्माण और स्थानीय कार्यों के लिए संदर्भ।'
                : 'स्थानिक मिळकत कर भरणा, बांधकाम व स्थानिक व्यवहारांसाठी संदर्भ.'),
        legalClarification: isEn
            ? 'Important Legal Notice: Form 8 is strictly a tax assessment and fiscal record maintained by the Gram Panchayat. It is NOT legal proof of property ownership or title. Ownership title is verified via Revenue 7/12 extract or City Survey Property Card.'
            : (isHi
                ? 'महत्वपूर्ण सूचना: प्रारूप ८ केवल ग्राम पंचायत का कर निर्धारण और मूल्यांकन दस्तावेज है। यह स्वामित्व (मालिकाना हक) का कानूनी प्रमाण नहीं है। स्वामित्व के लिए ७/१२ या सिटी सर्वे प्रॉपर्टी कार्ड मान्य होता है।'
                : 'महत्त्वाची सूचना: नमुना ८ हा केवळ ग्रामपंचायतीचा कर आकारणी व मूल्यांकनाचा दस्तऐवज आहे. हा मालकी हक्काचा कायदेशीर पुरावा नाही. मालकी हक्कासाठी ७/१२ किंवा सिटी सर्व्हे प्रॉपर्टी कार्ड ग्राह्य मानले जाते.'),
        eligibility: isEn
            ? [
                'Property or structure must be recorded in the Gram Panchayat Assessment Register.'
              ]
            : (isHi
                ? [
                    'गांव में स्थित इमारत या जमीन का ग्राम पंचायत रिकॉर्ड में दर्ज होना आवश्यक।'
                  ]
                : [
                    'गावातील इमारती व जमिनींची ग्रामपंचायत दप्तरी नोंद असणे आवश्यक.'
                  ]),
        benefits: isEn
            ? [
                'Official details of assessed carpet area, construction type, and annual municipal tax.'
              ]
            : (isHi
                ? [
                    'गृह कर मूल्यांकन, क्षेत्रफल एवं कर निर्धारण का आधिकारिक विवरण।'
                  ]
                : ['घरपट्टी मूल्यांकन, क्षेत्रफळ व कर आकारणीचा अधिकृत तपशील.']),
        mandatoryDocuments: isEn
            ? ['Property Assessment / House Number', 'Owner\'s Full Name']
            : (isHi
                ? ['संपत्ति क्रमांक / मकान नंबर', 'मालिक का नाम']
                : ['मिळकत क्रमांक / घर क्रमांक', 'मालकाचे नाव']),
        optionalDocuments: isEn
            ? ['Previous Year Tax Receipt']
            : (isHi ? ['पिछले वर्ष की कर रसीद'] : ['मागील वर्षाची कर पावती']),
        procedure: isEn
            ? [
                '1. Submit application with property assessment number.',
                '2. Verification against assessment ledger.',
                '3. Certified computerized Form 8 extract issued.'
              ]
            : (isHi
                ? [
                    '१. मकान नंबर या संपत्ति क्रमांक दर्ज कर आवेदन करें।',
                    '२. रिकॉर्ड सत्यापन के बाद आधिकारिक कंप्यूटरीकृत प्रारूप ८ प्राप्त होता है।'
                  ]
                : [
                    '१. घर क्रमांक किंवा मिळकत क्रमांक नोंदवून अर्ज करा.',
                    '२. दप्तर पडताळणीनंतर अधिकृत संगणकीकृत नमुना ८ उतारा मिळतो.'
                  ]),
        availabilityClassification: isEn
            ? 'Maintained by Gram Panchayat'
            : (isHi ? 'ग्राम पंचायत में उपलब्ध' : 'ग्रामपंचायतीमध्ये उपलब्ध'),
        govtFee: isEn
            ? '₹20 per copy'
            : (isHi ? '₹२० प्रति प्रति' : '₹२० प्रति प्रत'),
        processingDays: isEn
            ? '2 to 4 working days'
            : (isHi ? '२ से ४ कार्य दिवस' : '२ ते ४ कामाचे दिवस'),
        officialPortalUrl: 'https://aaplesarkar.mahaonline.gov.in',
      ),
    ];

    if (category == 'certificates') {
      return all.where((s) => s.category == 'certificates').toList();
    } else if (category == 'property') {
      return all.where((s) => s.category == 'property').toList();
    }
    return all;
  }

  List<VillageDevelopmentItem> _getFallbackDevelopmentInfo(String lang) {
    final isEn = lang == 'en';
    final isHi = lang == 'hi';

    return [
      VillageDevelopmentItem(
        id: 'gpdp_plan',
        category: 'development',
        title: isEn
            ? 'Village Development Plan (GPDP)'
            : (isHi
                ? 'ग्राम पंचायत विकास योजना (GPDP)'
                : 'ग्रामपंचायत विकास आराखडा (GPDP)'),
        titleEn: 'Village Development Plan (GPDP)',
        titleMr: 'ग्रामपंचायत विकास आराखडा (GPDP)',
        titleHi: 'ग्राम पंचायत विकास योजना (GPDP)',
        reportingYear: isEn ? '2024-2025 / 2025-2026' : '२०२४-२०२५ / २०२५-२०२६',
        description: isEn
            ? 'Comprehensive annual plan approved in Gram Sabha covering water, roads, education, public health, and rural infrastructure.'
            : (isHi
                ? 'ग्राम सभा में स्वीकृत गांव की पेयजल, सड़क, शिक्षा, स्वास्थ्य एवं आंगनवाड़ी विकास कार्यों की वार्षिक समग्र योजना।'
                : 'ग्रामसभेत मंजूर झालेला गावातील पाणी, रस्ते, शिक्षण, आरोग्य व अंगणवाडी कामांचा वार्षिक सर्वंकष आराखडा.'),
        source: isEn
            ? 'Rural Development Dept, Maharashtra & eGramSwaraj'
            : (isHi
                ? 'ग्राम विकास विभाग एवं ई-ग्रामस्वराज'
                : 'महाराष्ट्र शासन ग्रामविकास विभाग व ई-ग्रामस्वराज'),
        status: isEn
            ? 'Available / Approved by Gram Sabha'
            : (isHi
                ? 'उपलब्ध / ग्राम सभा में स्वीकृत'
                : 'उपलब्ध / ग्रामसभेत मंजूर'),
        isDigitallyAvailable: true,
        officialUrl: 'https://egramswaraj.gov.in',
        summary: isEn
            ? 'Approved grassroots infrastructure projects financed under 15th Finance Commission.'
            : (isHi
                ? '१५वें वित्त आयोग और राज्य सरकार के अनुदान से स्वीकृत बुनियादी ढांचा कार्य।'
                : '१५ वा वित्त आयोग आणि राज्य शासनाच्या निधीतून मंजूर झालेली विकासकामे.'),
      ),
    ];
  }

  List<GovernmentSchemeItem> _getFallbackSchemes(String lang) {
    final isEn = lang == 'en';
    final isHi = lang == 'hi';

    return [
      GovernmentSchemeItem(
        id: 'pmay_g',
        category: 'schemes',
        title: isEn
            ? 'Pradhan Mantri Awas Yojana – Gramin (PMAY-G)'
            : (isHi
                ? 'प्रधानमंत्री आवास योजना – ग्रामीण (PMAY-G)'
                : 'प्रधानमंत्री आवास योजना – ग्रामीण (PMAY-G)'),
        titleEn: 'Pradhan Mantri Awas Yojana – Gramin (PMAY-G)',
        titleMr: 'प्रधानमंत्री आवास योजना – ग्रामीण (PMAY-G)',
        titleHi: 'प्रधानमंत्री आवास योजना – ग्रामीण (PMAY-G)',
        department: isEn
            ? 'Ministry of Rural Development / DRDA'
            : (isHi
                ? 'ग्रामीण विकास मंत्रालय / DRDA'
                : 'ग्रामीण विकास मंत्रालय / जिल्हा ग्रामीण विकास यंत्रणा'),
        implementingAuthority: isEn
            ? 'Gram Panchayat & Panchayat Samiti'
            : (isHi
                ? 'ग्राम पंचायत एवं पंचायत समिति'
                : 'ग्रामपंचायत व पंचायत समिती'),
        description: isEn
            ? 'Financial assistance for constructing pucca houses with basic amenities for eligible homeless families living in kutcha dwellings.'
            : (isHi
                ? 'ग्रामीण क्षेत्रों में बेघर और कच्चे मकानों में रहने वाले पात्र परिवारों को पक्का मकान निर्माण हेतु वित्तीय सहायता।'
                : 'ग्रामीण भागातील बेघर व कच्च्या घरात राहणाऱ्या पात्र कुटुंबांना पक्के घर बांधण्यासाठी आर्थिक अनुदान.'),
        benefits: isEn
            ? '₹1,20,000 direct bank transfer + ₹12,000 for toilet under Swachh Bharat Mission + 90 days of unskilled wage labor.'
            : (isHi
                ? '₹१,२०,००० सीधे बैंक खाते में + शौचालय हेतु ₹१२,००० + मनरेगा अंतर्गत ९० दिनों का पारिश्रमिक।'
                : '₹१,२०,००० थेट बँक खात्यात + स्वच्छ भारत मिशन अंतर्गत शौचालयासाठी ₹१२,००० + मनरेगा अंतर्गत ९० दिवसांची मजुरी.'),
        eligibility: isEn
            ? [
                'Families listed in SECC 2011 housing deprivation list or Awas Plus portal.',
                'Must not possess a pucca house anywhere in India.'
              ]
            : (isHi
                ? [
                    'SECC २०११ सूची या आवास प्लस सर्वेक्षण में दर्ज पात्र परिवार।',
                    'स्वयं का पक्का मकान नहीं होना चाहिए।'
                  ]
                : [
                    'SECC २०११ च्या यादीत नाव असलेले किंवा आवास प्लस सर्व्हेत नोंद असलेले कुटुंब.',
                    'स्वतःचे पक्के घर नसावे.'
                  ]),
        mandatoryDocuments: isEn
            ? [
                'Aadhaar Card and Bank Passbook',
                'Form 8 Extract or 7/12 Land Record',
                'MGNREGA Job Card'
              ]
            : (isHi
                ? [
                    'आधार कार्ड और बैंक पासबुक',
                    'जमीन का ७/१२ या प्रारूप ८ नकल',
                    'मनरेगा जॉब कार्ड'
                  ]
                : [
                    'आधार कार्ड व बँक पासबुक',
                    'जागेचा ७/१२ किंवा नमुना ८ उतारा',
                    'जॉब कार्ड (मनरेगा)'
                  ]),
        procedure: isEn
            ? [
                '1. Selection based on Awas Plus priority list.',
                '2. Verification in Gram Sabha.',
                '3. Staged geo-tagged inspection and DBT transfers.'
              ]
            : (isHi
                ? [
                    '१. आवास प्लस सूची की प्राथमिकता अनुसार चयन।',
                    '२. ग्राम सभा में अनुमोदन।',
                    '३. जियो-टैगिंग के बाद किश्तें सीधे खाते में जमा।'
                  ]
                : [
                    '१. आवास प्लस यादीतील प्राधान्यक्रमानुसार निवड.',
                    '२. ग्रामसभेत मंजुरी.',
                    '३. जिओ-टॅग होऊन खात्यावर हप्ते जमा.'
                  ]),
        officialPortalUrl: 'https://pmayg.nic.in',
        source: 'Ministry of Rural Development, Govt of India',
        lastUpdated:
            isEn ? 'January 2025' : (isHi ? 'जनवरी २०२५' : 'जानेवारी २०२५'),
      ),
    ];
  }

  VillageProfileData _getFallbackVillageProfile(String lang) {
    final isEn = lang == 'en';
    final isHi = lang == 'hi';

    return VillageProfileData(
      villageName: 'Shivaji Nagar',
      district: 'Pune',
      taluka: 'Haveli',
      state: 'Maharashtra',
      population: isEn
          ? '2,450 (approx.)'
          : (isHi ? '२,४५० (अनुमानित)' : '२,४५० (अंदाजे)'),
      households: isEn ? '480' : '४८०',
      farmersCount: isEn ? '310' : '३१०',
      schoolsCount: isEn
          ? '2 (Primary & Secondary School)'
          : (isHi
              ? '२ (प्राथमिक एवं माध्यमिक)'
              : '२ (प्राथमिक शाळा व माध्यमिक शाळा)'),
      anganwadiCount: isEn
          ? '2 Anganwadi Centres'
          : (isHi ? '२ आंगनवाड़ी केंद्र' : '२ अंगणवाडी केंद्रे'),
      drinkingWater: isEn
          ? 'Jal Jeevan Mission Tap Water Scheme + 2 Public Wells'
          : (isHi
              ? 'जल जीवन मिशन नल योजना + २ सार्वजनिक कुएं'
              : 'जल जीवन मिशन नळ योजना + २ सार्वजनिक विहिरी'),
      roadCondition: isEn
          ? '85% asphalt and concrete roads'
          : (isHi
              ? '८५% पक्की डामर एवं सीमेंट सड़कें'
              : 'गावात ८५% डांबरी व सिमेंट काँक्रीट रस्ते'),
      sanitationStatus: isEn
          ? '100% individual toilets (ODF Village) + waste collection'
          : (isHi
              ? '१००% व्यक्तिगत शौचालय (ODF गांव)'
              : '१००% वैयक्तिक शौचालय (ODF गाव)'),
      electricity: isEn
          ? '24x7 MSEDCL power + solar lights'
          : (isHi
              ? '२४ घंटे विद्युत आपूर्ति + सौर लाइट'
              : 'महावितरण २४ तास वीज + सौर दिवे'),
      developmentProjects: isEn
          ? 'Community hall construction in progress'
          : (isHi
              ? 'सामुदायिक भवन निर्माण कार्य प्रगति पर'
              : 'नवीन समाज मंदिर बांधकाम चालू'),
      source: isEn
          ? 'Gram Panchayat Official Digital Records'
          : (isHi
              ? 'ग्राम पंचायत आधिकारिक रिकॉर्ड'
              : 'ग्रामपंचायत अधिकृत दप्तर'),
      lastUpdated:
          isEn ? 'January 2025' : (isHi ? 'जनवरी २०२५' : 'जानेवारी २०२५'),
    );
  }
}
