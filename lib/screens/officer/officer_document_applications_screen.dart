import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../services/api_config.dart';
import '../../services/auth_api_service.dart';
import '../../services/document_api_service.dart';

class OfficerDocumentApplicationsScreen extends StatefulWidget {
  const OfficerDocumentApplicationsScreen({super.key});

  @override
  State<OfficerDocumentApplicationsScreen> createState() =>
      _OfficerDocumentApplicationsScreenState();
}

class _OfficerDocumentApplicationsScreenState
    extends State<OfficerDocumentApplicationsScreen> {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color primaryGreen = Color(0xFF087A3E);

  List<DocumentApplicationRecord> _applications = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _selectedFilter = 'All';
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchApplications();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _t(String key) => AppLanguage.instance.translate(key);

  Future<void> _fetchApplications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await DocumentApiService.instance.getOfficerApplications();
      if (!mounted) return;
      setState(() {
        _applications = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
      case 'approved':
        return Colors.green.shade700;
      case 'under review':
        return Colors.orange.shade700;
      case 'additional documents required':
        return Colors.purple.shade700;
      case 'rejected':
        return Colors.red.shade700;
      case 'submitted':
      default:
        return const Color(0xFF1E88E5);
    }
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    return '$d/$m/$y';
  }

  Future<void> _pickAndUploadDocument(
    DocumentApplicationRecord appRecord,
    BuildContext dialogContext,
    ValueChanged<bool> setUploading,
  ) async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );

      if (files.isEmpty) return;
      final file = files.first;
      final Uint8List bytes = await file.xFile.readAsBytes();
      if (bytes.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t('Selected file is empty or could not be read.')),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (bytes.lengthInBytes > 5 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t('File size exceeds the 5 MB limit.')),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      setUploading(true);

      final extension = (file.extension ?? 'pdf').toLowerCase();
      String mime = 'application/pdf';
      if (extension == 'jpg' || extension == 'jpeg') {
        mime = 'image/jpeg';
      } else if (extension == 'png') {
        mime = 'image/png';
      }

      final b64 = base64Encode(bytes);
      await DocumentApiService.instance.uploadCompletedDocument(
        applicationId: appRecord.id,
        fileName: file.name,
        contentBase64: b64,
        mimeType: mime,
        documentTag: 'completed_document',
      );

      if (!mounted) return;
      if (dialogContext.mounted) {
        setUploading(false);
        Navigator.pop(dialogContext);
      }
      await _fetchApplications();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_t('Document uploaded successfully for')} ${appRecord.applicantName}!',
          ),
          backgroundColor: primaryGreen,
        ),
      );
    } catch (e) {
      if (dialogContext.mounted) setUploading(false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_t('Upload failed:')} $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showRequestDetailsDialog(DocumentApplicationRecord item) {
    final supportingAttachments = item.attachments
        .where((a) => a['document_tag'] != 'completed_document')
        .toList();
    final completedDocuments = item.attachments
        .where((a) => a['document_tag'] == 'completed_document')
        .toList();
    var isUploading = false;

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
          contentPadding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          title: Row(
            children: [
              const Icon(Icons.description_outlined,
                  color: primaryGreen, size: 26),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.documentTitle,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _getStatusColor(item.status).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _t(item.status),
                  style: TextStyle(
                    color: _getStatusColor(item.status),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Section 1: Villager Profile Information
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F7F5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E9E3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.person_outline,
                                size: 16, color: primaryGreen),
                            const SizedBox(width: 6),
                            Text(
                              item.applicantName,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.phone_outlined,
                                size: 15, color: Colors.black54),
                            const SizedBox(width: 6),
                            Text(
                              item.phoneNumber,
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.black87),
                            ),
                            if (item.email != null &&
                                item.email!.isNotEmpty) ...[
                              const SizedBox(width: 12),
                              const Icon(Icons.email_outlined,
                                  size: 15, color: Colors.black54),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  item.email!,
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.black87),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_t('Application No:')} ${item.applicationNumber}  •  ${_t('Date:')} ${_formatDate(item.createdAt)}',
                          style: const TextStyle(
                              fontSize: 11, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  OutlinedButton.icon(
                    onPressed: () => _changeApplicationStatus(item),
                    icon: const Icon(Icons.edit_note_rounded),
                    label: Text(_t('Update Application Status')),
                  ),
                  const SizedBox(height: 14),

                  // Section 2: Details entered by the villager
                  Text(
                    _t('Applicant Details & Purpose:'),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  if (item.details.isEmpty)
                    Text(
                      _t('Standard certificate request submitted by citizen.'),
                      style:
                          const TextStyle(fontSize: 12, color: Colors.black54),
                    )
                  else
                    ...item.details.entries.map((entry) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_t(entry.key.toString())}: ',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black54,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  entry.value?.toString() ?? '-',
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.black87),
                                ),
                              ),
                            ],
                          ),
                        )),
                  const SizedBox(height: 14),

                  // Section 3: Supporting Attachments submitted by villager
                  Text(
                    '${_t('Supporting Attachments')} (${supportingAttachments.length}):',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  if (supportingAttachments.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _t('No supporting files attached by applicant.'),
                        style: const TextStyle(
                            fontSize: 11, color: Colors.black54),
                      ),
                    )
                  else
                    ...supportingAttachments.map((att) => Card(
                          margin: const EdgeInsets.only(bottom: 6),
                          elevation: 0,
                          color: const Color(0xFFF9FBF9),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: const BorderSide(color: Color(0xFFE2E9E3)),
                          ),
                          child: ListTile(
                            dense: true,
                            leading: const Icon(Icons.attach_file,
                                color: primaryGreen, size: 20),
                            title: Text(
                              att['file_name']?.toString() ??
                                  _t('Proof Document'),
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              'Tag: ${att['document_tag'] ?? 'Document Proof'}',
                              style: const TextStyle(fontSize: 10),
                            ),
                          ),
                        )),
                  const SizedBox(height: 14),

                  // Section 4: Uploaded Completed Document
                  Text(
                    _t('Completed Official Document:'),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  if (completedDocuments.isNotEmpty)
                    ...completedDocuments.map((cd) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF5EE),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFBCE3C9)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle,
                                  color: primaryGreen, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cd['file_name']?.toString() ??
                                          _t('Completed Certificate'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: primaryGreen,
                                      ),
                                    ),
                                    Text(
                                      '${_t('Uploaded')} • ${_t('Ready for Villager Download')}',
                                      style: const TextStyle(
                                          fontSize: 10, color: Colors.black54),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ))
                  else
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: Colors.amber.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline,
                              color: Colors.orange, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _t('No completed document uploaded yet. Upload the prepared certificate below.'),
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.black87),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),

                  // Section 5: Action Button to Upload Document
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryGreen,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 44),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: isUploading
                        ? null
                        : () => _pickAndUploadDocument(
                              item,
                              context,
                              (uploading) => setDialogState(
                                () => isUploading = uploading,
                              ),
                            ),
                    icon: isUploading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.upload_file_rounded, size: 20),
                    label: Text(
                      isUploading
                          ? _t('Uploading...')
                          : completedDocuments.isEmpty
                              ? _t('Upload Completed Document for Villager')
                              : _t('Upload Revised / Additional Document'),
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(_t('Close')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeApplicationStatus(
    DocumentApplicationRecord item,
  ) async {
    const statuses = [
      'Under Review',
      'Additional Documents Required',
      'Approved',
      'Rejected',
      'Completed',
    ];
    final remarksController = TextEditingController(
      text: item.officerRemarks ?? '',
    );
    final rejectionController = TextEditingController(
      text: item.rejectionReason ?? '',
    );
    final formKey = GlobalKey<FormState>();
    var selectedStatus =
        statuses.contains(item.status) ? item.status : statuses.first;

    try {
      final status = await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text(_t('Update Application Status')),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedStatus,
                    decoration: InputDecoration(
                      labelText: _t('Status'),
                    ),
                    items: statuses
                        .map(
                          (status) => DropdownMenuItem(
                            value: status,
                            child: Text(_t(status)),
                          ),
                        )
                        .toList(),
                    onChanged: (status) {
                      if (status != null) {
                        setDialogState(() => selectedStatus = status);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: remarksController,
                    decoration: InputDecoration(
                      labelText: _t('Officer remarks (optional)'),
                    ),
                    maxLines: 2,
                  ),
                  if (selectedStatus == 'Rejected') ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: rejectionController,
                      decoration: InputDecoration(
                        labelText: _t('Rejection reason'),
                      ),
                      maxLines: 2,
                      validator: (value) {
                        if (selectedStatus == 'Rejected' &&
                            (value == null || value.trim().isEmpty)) {
                          return _t('Rejection reason is required.');
                        }
                        return null;
                      },
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(_t('Cancel')),
              ),
              ElevatedButton(
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.pop(dialogContext, selectedStatus);
                  }
                },
                child: Text(_t('Save')),
              ),
            ],
          ),
        ),
      );

      if (status == null) return;

      await DocumentApiService.instance.updateApplicationStatus(
        applicationId: item.id,
        status: status,
        officerRemarks: remarksController.text.trim(),
        rejectionReason:
            status == 'Rejected' ? rejectionController.text.trim() : '',
      );

      if (!mounted) return;
      Navigator.pop(context);
      await _fetchApplications();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('Application status updated.'))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_t('Status update failed:')} $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      remarksController.dispose();
      rejectionController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _applications.where((item) {
      if (_selectedFilter != 'All' &&
          item.status.toLowerCase() != _selectedFilter.toLowerCase()) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchApp = item.applicationNumber.toLowerCase().contains(q);
        final matchName = item.applicantName.toLowerCase().contains(q);
        final matchTitle = item.documentTitle.toLowerCase().contains(q);
        if (!matchApp && !matchName && !matchTitle) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      appBar: AppBar(
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        title: Text(
          _t('दाखले व अर्ज व्यवस्थापन'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchApplications,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: _t('Search applicant, app number, or document...'),
                  prefixIcon: const Icon(Icons.search, color: primaryGreen),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE2E9E3)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE2E9E3)),
                  ),
                ),
                onChanged: (val) => setState(() => _searchQuery = val.trim()),
              ),
            ),

            // Filter Pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  'All',
                  'Submitted',
                  'Under Review',
                  'Additional Documents Required',
                  'Completed',
                  'Approved',
                  'Rejected',
                ].map((f) {
                  final isSelected = _selectedFilter == f;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      selected: isSelected,
                      label: Text(
                        _t(f),
                        style: TextStyle(
                          fontSize: 12,
                          color: isSelected ? Colors.white : Colors.black87,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      selectedColor: primaryGreen,
                      backgroundColor: Colors.white,
                      onSelected: (_) => setState(() => _selectedFilter = f),
                    ),
                  );
                }).toList(),
              ),
            ),
            const Divider(height: 1),

            // Applications List
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: primaryGreen))
                  : _errorMessage != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_errorMessage!,
                                    textAlign: TextAlign.center),
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  onPressed: _fetchApplications,
                                  child: Text(_t('Try again')),
                                ),
                              ],
                            ),
                          ),
                        )
                      : filtered.isEmpty
                          ? Center(
                              child: Text(
                                _t('No document requests found.'),
                                style: TextStyle(color: Colors.grey.shade600),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _fetchApplications,
                              color: primaryGreen,
                              child: ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  final item = filtered[index];
                                  final color = _getStatusColor(item.status);
                                  final hasUploadedDoc = item.attachments.any(
                                    (a) =>
                                        a['document_tag'] ==
                                        'completed_document',
                                  );

                                  return Material(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    elevation: 1,
                                    shadowColor:
                                        Colors.black.withValues(alpha: 0.05),
                                    child: InkWell(
                                      onTap: () =>
                                          _showRequestDetailsDialog(item),
                                      borderRadius: BorderRadius.circular(16),
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    item.documentTitle,
                                                    style: const TextStyle(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color(0xFF263238),
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: color.withValues(
                                                        alpha: 0.12),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: Text(
                                                    _t(item.status),
                                                    style: TextStyle(
                                                      color: color,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.person_outline,
                                                  size: 15,
                                                  color: Colors.black54,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  item.applicantName,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                                const Spacer(),
                                                const Icon(
                                                  Icons.phone_outlined,
                                                  size: 14,
                                                  color: Colors.black45,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  item.phoneNumber,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.black54,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  '${_t('Application No:')} ${item.applicationNumber}',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.black45,
                                                  ),
                                                ),
                                                Text(
                                                  _formatDate(item.createdAt),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.black45,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const Divider(height: 18),
                                            Row(
                                              children: [
                                                Icon(
                                                  hasUploadedDoc
                                                      ? Icons
                                                          .check_circle_outline
                                                      : Icons
                                                          .upload_file_outlined,
                                                  size: 16,
                                                  color: hasUploadedDoc
                                                      ? primaryGreen
                                                      : const Color(0xFFE58A19),
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  hasUploadedDoc
                                                      ? _t(
                                                          'Completed Document Available')
                                                      : _t(
                                                          'Pending Document Upload'),
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: hasUploadedDoc
                                                        ? primaryGreen
                                                        : const Color(
                                                            0xFFE58A19),
                                                  ),
                                                ),
                                                const Spacer(),
                                                Text(
                                                  _t('Tap to Inspect & Upload >'),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: primaryGreen,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
