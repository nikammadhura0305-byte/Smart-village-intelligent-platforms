import 'dart:typed_data';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../language/app_language.dart';
import '../../services/auth_api_service.dart';
import '../../services/document_api_service.dart';
import 'my_applications_screen.dart';

class ApplyDocumentScreen extends StatefulWidget {
  final DocumentServiceItem service;

  const ApplyDocumentScreen({super.key, required this.service});

  @override
  State<ApplyDocumentScreen> createState() => _ApplyDocumentScreenState();
}

class _ApplyDocumentScreenState extends State<ApplyDocumentScreen> {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color primaryGreen = Color(0xFF087A3E);

  int _currentStep = 0;
  bool _isSubmitting = false;

  final _formKey = GlobalKey<FormState>();

  // Citizen Profile Controllers (Prefilled)
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _villageController = TextEditingController();
  final _talukaController = TextEditingController();
  final _districtController = TextEditingController();

  // Document Specific Controllers
  final _field1Controller = TextEditingController();
  final _field2Controller = TextEditingController();
  final _field3Controller = TextEditingController();

  // Attached files map: tag -> {name, bytes, mime, isMandatory}
  final Map<String, _AttachmentDraft> _attachments = {};

  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    AppLanguage.instance.addListener(_onLanguageChanged);
    _loadCitizenProfile();
    _initAttachmentSlots();
  }

  void _onLanguageChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadCitizenProfile() async {
    final cached = await AuthApiService.instance.getCachedUserProfile();
    if (cached != null && mounted) {
      setState(() {
        _nameController.text = cached['full_name']?.toString() ?? '';
        _phoneController.text = cached['phone_number']?.toString() ?? '';
        _emailController.text = cached['email']?.toString() ?? '';
        final v = cached['village'];
        if (v is Map) {
          _villageController.text = v['name']?.toString() ?? '';
          _talukaController.text = v['taluka']?.toString() ?? '';
          _districtController.text = v['district']?.toString() ?? '';
        }
      });
    }

    try {
      final user = await AuthApiService.instance.getCurrentUser();
      if (!mounted) return;
      setState(() {
        if (_nameController.text.isEmpty) {
          _nameController.text = user['full_name']?.toString() ?? '';
        }
        if (_phoneController.text.isEmpty) {
          _phoneController.text = user['phone_number']?.toString() ?? '';
        }
        if (_emailController.text.isEmpty) {
          _emailController.text = user['email']?.toString() ?? '';
        }
        final v = user['village'];
        if (v is Map) {
          _villageController.text = v['name']?.toString() ?? '';
          _talukaController.text = v['taluka']?.toString() ?? '';
          _districtController.text = v['district']?.toString() ?? '';
        }
      });
    } catch (_) {}
  }

  void _initAttachmentSlots() {
    for (int i = 0; i < widget.service.mandatoryDocuments.length; i++) {
      final label = widget.service.mandatoryDocuments[i];
      final tag = 'mandatory_${i + 1}';
      _attachments[tag] = _AttachmentDraft(label: label, isMandatory: true);
    }
    for (int i = 0; i < widget.service.optionalDocuments.length; i++) {
      final label = widget.service.optionalDocuments[i];
      final tag = 'optional_${i + 1}';
      _attachments[tag] = _AttachmentDraft(label: label, isMandatory: false);
    }
  }

  @override
  void dispose() {
    AppLanguage.instance.removeListener(_onLanguageChanged);
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _villageController.dispose();
    _talukaController.dispose();
    _districtController.dispose();
    _field1Controller.dispose();
    _field2Controller.dispose();
    _field3Controller.dispose();
    super.dispose();
  }

  Future<void> _pickFileForSlot(String tag) async {
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: primaryGreen),
              title: Text(AppLanguage.instance.translate('गॅलरीतून फोटो निवडा (JPG/PNG)')),
              onTap: () async {
                Navigator.pop(ctx);
                final img = await _imagePicker.pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 85,
                );
                if (img != null) {
                  final bytes = await img.readAsBytes();
                  if (bytes.lengthInBytes > 5 * 1024 * 1024) {
                    _showError(AppLanguage.instance.translate('फाइलचा आकार 5MB पेक्षा कमी असावा.'));
                    return;
                  }
                  setState(() {
                    _attachments[tag]?.fileName = img.name;
                    _attachments[tag]?.bytes = bytes;
                    _attachments[tag]?.mimeType = 'image/jpeg';
                  });
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined, color: primaryGreen),
              title: Text(AppLanguage.instance.translate('दस्तऐवज फाइल निवडा (PDF)')),
              onTap: () async {
                Navigator.pop(ctx);
                final files = await FilePicker.pickFiles(
                  type: FileType.custom,
                  allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
                );
                if (files.isNotEmpty) {
                  final file = files.first;
                  final Uint8List bytes = await file.xFile.readAsBytes();
                  if (bytes.lengthInBytes > 5 * 1024 * 1024) {
                    _showError(AppLanguage.instance.translate('फाइलचा आकार 5MB पेक्षा कमी असावा.'));
                    return;
                  }
                  final ext = (file.extension ?? '').toLowerCase();
                  final mime = ext == 'pdf'
                      ? 'application/pdf'
                      : ext == 'png'
                          ? 'image/png'
                          : 'image/jpeg';
                  setState(() {
                    _attachments[tag]?.fileName = file.name;
                    _attachments[tag]?.bytes = bytes;
                    _attachments[tag]?.mimeType = mime;
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _removeFile(String tag) {
    setState(() {
      _attachments[tag]?.fileName = null;
      _attachments[tag]?.bytes = null;
      _attachments[tag]?.mimeType = null;
    });
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  bool _validateStep1() {
    if (!_formKey.currentState!.validate()) return false;
    return true;
  }

  bool _validateStep2() {
    for (final entry in _attachments.entries) {
      if (entry.value.isMandatory && entry.value.bytes == null) {
        _showError(
          '${AppLanguage.instance.translate('कृपया अनिवार्य कागदपत्र अपलोड करा:')} ${entry.value.label}',
        );
        return false;
      }
    }
    return true;
  }

  Future<void> _submitApplication() async {
    setState(() => _isSubmitting = true);

    try {
      final details = <String, dynamic>{
        'village': _villageController.text.trim(),
        'taluka': _talukaController.text.trim(),
        'district': _districtController.text.trim(),
        'field_1': _field1Controller.text.trim(),
        'field_2': _field2Controller.text.trim(),
        'field_3': _field3Controller.text.trim(),
      };

      final List<Map<String, String>> attachmentsPayload = [];
      for (final entry in _attachments.entries) {
        if (entry.value.bytes != null) {
          attachmentsPayload.add({
            'document_tag': entry.key,
            'file_name': entry.value.fileName ?? '${entry.key}.pdf',
            'data_base64': base64Encode(entry.value.bytes!),
            'mime_type': entry.value.mimeType ?? 'application/pdf',
          });
        }
      }

      final result = await DocumentApiService.instance.applyForDocument(
        documentType: widget.service.id,
        documentTitle: widget.service.localizedTitle,
        applicantName: _nameController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        details: details,
        attachments: attachmentsPayload,
      );

      if (!mounted) return;

      _showSuccessDialog(result);
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showSuccessDialog(DocumentApplicationRecord record) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: const Icon(Icons.check_circle_rounded, color: primaryGreen, size: 54),
        title: Text(
          AppLanguage.instance.translate('अर्ज यशस्वीरित्या दाखल झाला!'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF5EE),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: primaryGreen.withValues(alpha: 0.3)),
              ),
              child: Column(
                children: [
                  Text(
                    AppLanguage.instance.translate('अर्ज संदर्भ क्रमांक (Ref No):'),
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    record.applicationNumber,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: primaryGreen,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              AppLanguage.instance.translate(
                'आपला अर्ज ग्रामपंचायत व महसूल विभागाकडे पडताळणीसाठी पाठवण्यात आला आहे. आपण "माझे अर्ज" विभागात स्थिती तपासू शकता.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade800, height: 1.3),
            ),
          ],
        ),
        actions: [
          Center(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => const MyApplicationsScreen(),
                  ),
                );
              },
              child: Text(AppLanguage.instance.translate('माझे अर्ज पहा (Track)')),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayTitle = widget.service.localizedTitle;

    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF7),
      appBar: AppBar(
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        title: Text(
          displayTitle,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _stepIndicator(),
            Expanded(
              child: _currentStep == 0
                  ? _buildStep1Form()
                  : _currentStep == 1
                      ? _buildStep2Uploads()
                      : _buildStep3Review(),
            ),
            _bottomControls(),
          ],
        ),
      ),
    );
  }

  Widget _stepIndicator() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      child: Row(
        children: [
          _stepChip(0, '१. माहिती'),
          _stepDivider(0),
          _stepChip(1, '२. कागदपत्रे'),
          _stepDivider(1),
          _stepChip(2, '३. पुनरावलोकन'),
        ],
      ),
    );
  }

  Widget _stepChip(int index, String label) {
    final isActive = _currentStep == index;
    final isDone = _currentStep > index;

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: isActive
              ? const Color(0xFFEAF5EE)
              : isDone
                  ? Colors.green.shade50
                  : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive
                ? primaryGreen
                : isDone
                    ? Colors.green
                    : Colors.transparent,
          ),
        ),
        child: Text(
          AppLanguage.instance.translate(label),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isActive || isDone ? FontWeight.bold : FontWeight.w500,
            color: isActive
                ? primaryGreen
                : isDone
                    ? Colors.green.shade800
                    : Colors.grey.shade600,
          ),
        ),
      ),
    );
  }

  Widget _stepDivider(int priorIndex) {
    return Container(
      width: 12,
      height: 1.5,
      color: _currentStep > priorIndex ? Colors.green : Colors.grey.shade300,
      margin: const EdgeInsets.symmetric(horizontal: 4),
    );
  }

  Widget _buildStep1Form() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _infoCard(
            'नागरिक तपशील (आपल्या प्रोफाईलवरून घेतलेले)',
            Icons.person_pin_rounded,
          ),
          const SizedBox(height: 12),
          _inputField(
            controller: _nameController,
            label: 'अर्जदाराचे पूर्ण नाव',
            icon: Icons.person_outline,
            required: true,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _inputField(
                  controller: _phoneController,
                  label: 'मोबाईल क्रमांक',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  required: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _inputField(
                  controller: _emailController,
                  label: 'ईमेल (पर्यायी)',
                  icon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _inputField(
                  controller: _villageController,
                  label: 'गाव',
                  icon: Icons.home_outlined,
                  required: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _inputField(
                  controller: _talukaController,
                  label: 'तालुका',
                  icon: Icons.location_city_outlined,
                  required: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _inputField(
                  controller: _districtController,
                  label: 'जिल्हा',
                  icon: Icons.map_outlined,
                  required: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _infoCard(
            'दाखल्यासाठी आवश्यक माहिती',
            Icons.feed_rounded,
          ),
          const SizedBox(height: 12),
          ..._getCustomFieldsForService(),
        ],
      ),
    );
  }

  List<Widget> _getCustomFieldsForService() {
    if (widget.service.id == 'income_certificate') {
      return [
        _inputField(
          controller: _field1Controller,
          label: 'कुटुंबाचे वार्षिक उत्पन्न (रुपयांमध्ये)',
          icon: Icons.currency_rupee_rounded,
          keyboardType: TextInputType.number,
          hint: 'उदा. 85000',
          required: true,
        ),
        const SizedBox(height: 12),
        _inputField(
          controller: _field2Controller,
          label: 'उत्पन्नाचा मुख्य स्रोत (उदा. शेती / मजुरी / नोकरी)',
          icon: Icons.work_outline_rounded,
          required: true,
        ),
        const SizedBox(height: 12),
        _inputField(
          controller: _field3Controller,
          label: 'दाखल्याचे प्रयोजन (उदा. शिष्यवृत्ती / प्रवेश / रेशन कार्ड)',
          icon: Icons.help_outline_rounded,
          required: true,
        ),
      ];
    } else if (widget.service.id == 'caste_certificate') {
      return [
        _inputField(
          controller: _field1Controller,
          label: 'प्रवर्ग (SC / ST / VJNT / OBC / SBC / SEBC)',
          icon: Icons.groups_outlined,
          hint: 'उदा. OBC',
          required: true,
        ),
        const SizedBox(height: 12),
        _inputField(
          controller: _field2Controller,
          label: 'पोटजात / जातीचे नाव',
          icon: Icons.badge_outlined,
          hint: 'उदा. कुणबी / मराठा-कुणबी',
          required: true,
        ),
        const SizedBox(height: 12),
        _inputField(
          controller: _field3Controller,
          label: 'मूळ गाव व जिल्हा (मानक दिनांकाचा पत्ता)',
          icon: Icons.history_edu_rounded,
          required: true,
        ),
      ];
    } else if (widget.service.id == 'domicile_certificate') {
      return [
        _inputField(
          controller: _field1Controller,
          label: 'महाराष्ट्रात वास्तव्याची वर्षे (किमान १५ वर्षे)',
          icon: Icons.date_range_rounded,
          keyboardType: TextInputType.number,
          hint: 'उदा. 20',
          required: true,
        ),
        const SizedBox(height: 12),
        _inputField(
          controller: _field2Controller,
          label: 'दाखल्याचे प्रयोजन (उदा. शैक्षणिक प्रवेश / सरकारी नोकरी)',
          icon: Icons.help_outline_rounded,
          required: true,
        ),
      ];
    } else if (widget.service.id == 'birth_certificate') {
      return [
        _inputField(
          controller: _field1Controller,
          label: 'मुलाचे / मुलीचे पूर्ण नाव',
          icon: Icons.child_care_rounded,
          required: true,
        ),
        const SizedBox(height: 12),
        _inputField(
          controller: _field2Controller,
          label: 'जन्मतारीख (दिवस-महिना-वर्ष)',
          icon: Icons.calendar_today_rounded,
          hint: 'DD-MM-YYYY',
          required: true,
        ),
        const SizedBox(height: 12),
        _inputField(
          controller: _field3Controller,
          label: 'जन्माचे ठिकाण (दवाखाना किंवा घराचा पत्ता)',
          icon: Icons.local_hospital_outlined,
          required: true,
        ),
      ];
    } else if (widget.service.id == 'death_certificate') {
      return [
        _inputField(
          controller: _field1Controller,
          label: 'मयत व्यक्तीचे पूर्ण नाव',
          icon: Icons.person_off_outlined,
          required: true,
        ),
        const SizedBox(height: 12),
        _inputField(
          controller: _field2Controller,
          label: 'मृत्यूची तारीख (DD-MM-YYYY)',
          icon: Icons.calendar_today_rounded,
          required: true,
        ),
        const SizedBox(height: 12),
        _inputField(
          controller: _field3Controller,
          label: 'मृत्यूचे ठिकाण व नातेसंबंध',
          icon: Icons.home_work_outlined,
          required: true,
        ),
      ];
    } else if (widget.service.id == 'ration_card') {
      return [
        _inputField(
          controller: _field1Controller,
          label: 'अपेक्षित रेशन कार्ड प्रकार (BPL / APL / अंत्योदय)',
          icon: Icons.credit_card_rounded,
          hint: 'उदा. BPL',
          required: true,
        ),
        const SizedBox(height: 12),
        _inputField(
          controller: _field2Controller,
          label: 'कुटुंबातील एकूण सदस्यांची संख्या',
          icon: Icons.family_restroom_rounded,
          keyboardType: TextInputType.number,
          required: true,
        ),
        const SizedBox(height: 12),
        _inputField(
          controller: _field3Controller,
          label: 'गॅस जोडणी तपशील (आहे / नाही, कंपनीचे नाव)',
          icon: Icons.propane_tank_outlined,
          required: true,
        ),
      ];
    }

    return [
      _inputField(
        controller: _field1Controller,
        label: 'अर्ज तपशील / शेरा',
        icon: Icons.note_outlined,
        required: true,
      ),
    ];
  }

  Widget _buildStep2Uploads() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _infoCard(
          'आवश्यक कागदपत्रे अपलोड करा (PDF / JPG / PNG - कमाल 5MB)',
          Icons.upload_file_rounded,
        ),
        const SizedBox(height: 14),
        ..._attachments.entries.map((entry) {
          final draft = entry.value;
          final isUploaded = draft.bytes != null;

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isUploaded
                    ? Colors.green.shade400
                    : draft.isMandatory
                        ? const Color(0xFFEF9A9A)
                        : Colors.grey.shade300,
                width: isUploaded || draft.isMandatory ? 1.4 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isUploaded ? Icons.check_circle_rounded : Icons.attach_file_rounded,
                      color: isUploaded ? primaryGreen : Colors.blueGrey,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        draft.label,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: draft.isMandatory
                            ? const Color(0xFFFFEBEE)
                            : const Color(0xFFECEFF1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        AppLanguage.instance.translate(draft.isMandatory ? 'अनिवार्य' : 'पर्यायी'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: draft.isMandatory ? const Color(0xFFC62828) : Colors.blueGrey.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (isUploaded)
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF5EE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.insert_drive_file_rounded, color: primaryGreen, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            draft.fileName ?? 'file',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.sync_rounded, color: Colors.blueGrey, size: 20),
                          tooltip: AppLanguage.instance.translate('बदला'),
                          onPressed: () => _pickFileForSlot(entry.key),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                          tooltip: AppLanguage.instance.translate('काढून टाका'),
                          onPressed: () => _removeFile(entry.key),
                        ),
                      ],
                    ),
                  )
                else
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: darkGreen,
                      side: BorderSide(color: darkGreen.withValues(alpha: 0.5)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      minimumSize: const Size(double.infinity, 44),
                    ),
                    icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                    label: Text(
                      AppLanguage.instance.translate('फाइल निवडा (Upload)'),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () => _pickFileForSlot(entry.key),
                  ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildStep3Review() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _infoCard(
          'अर्जाची माहिती तपासा व निश्चित करा',
          Icons.fact_check_rounded,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _reviewRow('दाखला प्रकार', widget.service.localizedTitle),
              _reviewRow('विभाग', widget.service.department),
              const Divider(height: 20),
              _reviewRow('अर्जदाराचे नाव', _nameController.text),
              _reviewRow('मोबाईल क्रमांक', _phoneController.text),
              if (_emailController.text.isNotEmpty)
                _reviewRow('ईमेल पत्ता', _emailController.text),
              _reviewRow(
                'पत्ता / गाव',
                '${_villageController.text}, ता. ${_talukaController.text}, जि. ${_districtController.text}',
              ),
              const Divider(height: 20),
              if (_field1Controller.text.isNotEmpty)
                _reviewRow('नोंदवलेली माहिती १', _field1Controller.text),
              if (_field2Controller.text.isNotEmpty)
                _reviewRow('नोंदवलेली माहिती २', _field2Controller.text),
              if (_field3Controller.text.isNotEmpty)
                _reviewRow('नोंदवलेली माहिती ३', _field3Controller.text),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _infoCard('जोडलेली कागदपत्रे', Icons.attachment_rounded),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: _attachments.entries
                .where((e) => e.value.bytes != null)
                .map((e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, color: primaryGreen, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${e.value.label}: ${e.value.fileName}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.amber.shade300),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, color: Colors.brown.shade700, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppLanguage.instance.translate(
                    'अर्ज दाखल केल्यानंतर ग्रामसक्षम प्रणालीवरून अधिकृत संदर्भ क्रमांक प्राप्त होईल व तो संबंधित विभागाकडे पाठवला जाईल.',
                  ),
                  style: TextStyle(fontSize: 11, color: Colors.brown.shade900, height: 1.3),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bottomControls() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        children: [
          if (_currentStep > 0)
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.blueGrey,
                  side: const BorderSide(color: Colors.blueGrey),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isSubmitting
                    ? null
                    : () => setState(() => _currentStep--),
                child: Text(AppLanguage.instance.translate('मागे')),
              ),
            ),
          if (_currentStep > 0) const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _isSubmitting ? null : _handleNextOrSubmit,
              child: _isSubmitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : Text(
                      _currentStep == 2
                          ? AppLanguage.instance.translate('अर्ज दाखल करा (Submit)')
                          : AppLanguage.instance.translate('पुढे चला'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  void _handleNextOrSubmit() {
    if (_currentStep == 0) {
      if (_validateStep1()) setState(() => _currentStep = 1);
    } else if (_currentStep == 1) {
      if (_validateStep2()) setState(() => _currentStep = 2);
    } else {
      _submitApplication();
    }
  }

  Widget _infoCard(String text, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF5EE),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, color: primaryGreen, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              AppLanguage.instance.translate(text),
              style: const TextStyle(
                color: darkGreen,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _inputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool required = false,
    TextInputType keyboardType = TextInputType.text,
    String? hint,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: '${AppLanguage.instance.translate(label)}${required ? " *" : ""}',
        hintText: hint,
        prefixIcon: Icon(icon, color: darkGreen, size: 20),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
      ),
      validator: required
          ? (v) => (v == null || v.trim().isEmpty)
              ? AppLanguage.instance.translate('कृपया ही माहिती भरा.')
              : null
          : null,
    );
  }

  Widget _reviewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              AppLanguage.instance.translate(label),
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentDraft {
  final String label;
  final bool isMandatory;
  String? fileName;
  List<int>? bytes;
  String? mimeType;

  _AttachmentDraft({
    required this.label,
    required this.isMandatory,
  });
}
