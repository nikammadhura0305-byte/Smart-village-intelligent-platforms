import 'package:flutter/material.dart';
import '../../language/app_language.dart';
import '../../services/officer_api_service.dart';

class OfficerFeedbackScreen extends StatefulWidget {
  const OfficerFeedbackScreen({super.key});

  @override
  State<OfficerFeedbackScreen> createState() => _OfficerFeedbackScreenState();
}

class _OfficerFeedbackScreenState extends State<OfficerFeedbackScreen> {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color lightGreen = Color(0xFFEAF5EE);

  bool _isLoading = true;
  String _selectedFilter = 'All';
  List<Map<String, dynamic>> _feedbackList = [];

  final List<String> _filters = ['All', 'suggestion', 'complaint_feedback', 'service_feedback'];

  @override
  void initState() {
    super.initState();
    _loadFeedback();
  }

  Future<void> _loadFeedback() async {
    setState(() => _isLoading = true);
    try {
      final list = await OfficerApiService.instance.getCitizenFeedback(
        type: _selectedFilter == 'All' ? null : _selectedFilter,
      );
      if (mounted) {
        setState(() {
          _feedbackList = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _filterLabel(String filter) {
    final lang = AppLanguage.instance;
    switch (filter) {
      case 'suggestion':
        return lang.translate('गावासाठी सूचना');
      case 'complaint_feedback':
        return lang.translate('तक्रार निवारण अभिप्राय');
      case 'service_feedback':
        return lang.translate('शासकीय सेवा अभिप्राय');
      default:
        return lang.translate('सर्व अभिप्राय');
    }
  }

  void _showActionDialog(Map<String, dynamic> item) {
    final noteController = TextEditingController(text: item['officer_note']?.toString() ?? '');
    String currentStatus = (item['status']?.toString().isNotEmpty == true) ? item['status'].toString() : 'Reviewed';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            AppLanguage.instance.translate('अभिप्राय कृती नोंदवा'),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${AppLanguage.instance.translate('नागरिक')}: ${item['citizen_name'] ?? 'नागरिक'}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  '${AppLanguage.instance.translate('अभिप्राय')}: "${item['comment'] ?? ''}"',
                  style: TextStyle(color: Colors.grey.shade700, fontStyle: FontStyle.italic),
                ),
                const Divider(height: 24),
                Text(
                  AppLanguage.instance.translate('कृती स्थिती निवडा:'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: currentStatus,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: [
                    DropdownMenuItem(value: 'Reviewed', child: Text(AppLanguage.instance.translate('तपासले / विचाराधीन'))),
                    DropdownMenuItem(value: 'Approved', child: Text(AppLanguage.instance.translate('मंजूर केले'))),
                    DropdownMenuItem(value: 'Implemented', child: Text(AppLanguage.instance.translate('अंमलात आणले'))),
                    DropdownMenuItem(value: 'Closed', child: Text(AppLanguage.instance.translate('पूर्ण / बंद'))),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => currentStatus = val);
                    }
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  AppLanguage.instance.translate('अधिकाऱ्याचा शेरा / कृती नोंद:'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: noteController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: AppLanguage.instance.translate('उदा. पाणी पुरवठा ऑपरेटरला सूचना दिली आहे.'),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLanguage.instance.translate('रद्द करा')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: darkGreen, foregroundColor: Colors.white),
              onPressed: () async {
                final note = noteController.text.trim();
                if (note.isEmpty) return;
                Navigator.pop(ctx);
                final id = item['id'];
                if (id is int) {
                  await OfficerApiService.instance.takeFeedbackAction(
                    feedbackId: id,
                    actionNote: note,
                    status: currentStatus,
                  );
                  _loadFeedback();
                }
              },
              child: Text(AppLanguage.instance.translate('जतन करा')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = AppLanguage.instance;

    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF7),
      appBar: AppBar(
        title: Text(lang.translate('नागरिक अभिप्राय व सहभाग कक्ष')),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Filter Chips Header
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _filters.map((f) {
                  final isSelected = _selectedFilter == f;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      selected: isSelected,
                      label: Text(_filterLabel(f)),
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : darkGreen,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                      selectedColor: darkGreen,
                      backgroundColor: lightGreen,
                      checkmarkColor: Colors.white,
                      onSelected: (selected) {
                        setState(() => _selectedFilter = f);
                        _loadFeedback();
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          // Content
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: darkGreen))
                : _feedbackList.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.rate_review_outlined, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              lang.translate('कोणताही अभिप्राय उपलब्ध नाही.'),
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        color: darkGreen,
                        onRefresh: _loadFeedback,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _feedbackList.length,
                          itemBuilder: (ctx, idx) {
                            final item = _feedbackList[idx];
                            final rating = (item['rating'] is num) ? (item['rating'] as num).toInt() : 5;
                            final status = item['status']?.toString() ?? 'Pending';
                            final hasAction = item['officer_note'] != null && item['officer_note'].toString().isNotEmpty;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(color: Colors.grey.shade200),
                              ),
                              elevation: 1,
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item['citizen_name']?.toString() ?? 'नागरिक',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: hasAction ? lightGreen : Colors.amber.shade50,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: hasAction ? darkGreen : Colors.amber.shade700,
                                              width: 0.8,
                                            ),
                                          ),
                                          child: Text(
                                            status,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: hasAction ? darkGreen : Colors.amber.shade900,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Row(
                                          children: List.generate(
                                            5,
                                            (sIdx) => Icon(
                                              sIdx < rating ? Icons.star : Icons.star_border,
                                              size: 18,
                                              color: Colors.amber.shade700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          _filterLabel(item['feedback_type']?.toString() ?? ''),
                                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                        ),
                                        const Spacer(),
                                        Text(
                                          item['created_at']?.toString() ?? '-',
                                          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      item['comment']?.toString() ?? '',
                                      style: const TextStyle(fontSize: 14, height: 1.3),
                                    ),
                                    if (hasAction) ...[
                                      const SizedBox(height: 12),
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: lightGreen,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                const Icon(Icons.verified, size: 16, color: darkGreen),
                                                const SizedBox(width: 6),
                                                Text(
                                                  '${lang.translate('अधिकाऱ्याची कृती')} (${item['reviewed_by'] ?? 'अधिकारी'}):',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                    color: darkGreen,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              item['officer_note']?.toString() ?? '',
                                              style: TextStyle(fontSize: 13, color: Colors.green.shade900),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: darkGreen,
                                          side: const BorderSide(color: darkGreen),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        onPressed: () => _showActionDialog(item),
                                        icon: const Icon(Icons.edit_note, size: 18),
                                        label: Text(lang.translate('कृती / शेरा नोंदवा')),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
