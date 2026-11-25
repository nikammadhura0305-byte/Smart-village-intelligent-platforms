import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../services/officer_api_service.dart';

class OfficerPropertyRecordsScreen extends StatefulWidget {
  const OfficerPropertyRecordsScreen({super.key});

  @override
  State<OfficerPropertyRecordsScreen> createState() =>
      _OfficerPropertyRecordsScreenState();
}

class _OfficerPropertyRecordsScreenState
    extends State<OfficerPropertyRecordsScreen> {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color primaryGreen = Color(0xFF087A3E);

  List<Map<String, dynamic>> _records = [];
  bool _isLoading = true;
  String _selectedType = 'All';
  final TextEditingController _searchCtrl = TextEditingController();

  final List<String> _filterTypes = [
    'All',
    'नमुना ८ (Form 8)',
    'घरपट्टी कर आकारणी (House Tax)',
    'बांधकाम परवानगी (NOC)',
  ];

  @override
  void initState() {
    super.initState();
    _fetchRecords();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchRecords() async {
    setState(() => _isLoading = true);
    try {
      final list = await OfficerApiService.instance.getPropertyRecords(
        recordType: _selectedType == 'All' ? null : _selectedType,
        search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _records = list;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  void _showAddRecordDialog() {
    final typeCtrl = TextEditingController(text: 'नमुना ८ (Form 8)');
    final propNumCtrl = TextEditingController();
    final ownerCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final statusCtrl = TextEditingController(text: 'Paid');
    final notesCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppLanguage.instance.translate('नवीन मालमत्ता नोंद / नमुना ८ जोडा'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: typeCtrl.text,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('नोंद प्रकार (Record Type)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: const [
                  DropdownMenuItem(value: 'नमुना ८ (Form 8)', child: Text('नमुना ८ (Form 8)')),
                  DropdownMenuItem(
                      value: 'घरपट्टी कर आकारणी (House Tax)',
                      child: Text('घरपट्टी कर आकारणी (House Tax)')),
                  DropdownMenuItem(
                      value: 'बांधकाम परवानगी (NOC)', child: Text('बांधकाम परवानगी (NOC)')),
                ],
                onChanged: (v) => typeCtrl.text = v ?? 'नमुना ८ (Form 8)',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: propNumCtrl,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('घर / मिळकत क्रमांक (Property No)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ownerCtrl,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('मालकाचे / भोगवटादाराचे नाव'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('वार्षिक कर आकारणी रक्कम (₹)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: statusCtrl.text,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('कर भरणा स्थिती (Tax Status)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: const [
                  DropdownMenuItem(value: 'Paid', child: Text('Paid (भरणा पूर्ण)')),
                  DropdownMenuItem(value: 'Pending', child: Text('Pending (थकबाकी)')),
                  DropdownMenuItem(value: 'Partial', child: Text('Partial (अंशतः भरणा)')),
                ],
                onChanged: (v) => statusCtrl.text = v ?? 'Paid',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('शेरा / तपशील (क्षेत्रफळ, बांधकाम इ.)'),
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
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (propNumCtrl.text.trim().isEmpty || ownerCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(ctx);
              final messenger = ScaffoldMessenger.of(context);
              try {
                await OfficerApiService.instance.createPropertyRecord(
                  recordType: typeCtrl.text,
                  propertyNumber: propNumCtrl.text.trim(),
                  ownerName: ownerCtrl.text.trim(),
                  assessmentAmount: double.tryParse(amountCtrl.text) ?? 0.0,
                  taxStatus: statusCtrl.text,
                  notes: notesCtrl.text.trim(),
                );
                await _fetchRecords();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(AppLanguage.instance.translate('मालमत्ता नोंद यशस्वीरित्या जोडली.')),
                    backgroundColor: primaryGreen,
                  ),
                );
              } catch (e) {
                messenger.showSnackBar(
                  SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                );
              }
            },
            child: Text(AppLanguage.instance.translate('जतन करा')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      appBar: AppBar(
        title: Text(AppLanguage.instance.translate('जमीन व मालमत्ता नोंदवही (नमुना ८)')),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'रिफ्रेश',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchRecords,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(AppLanguage.instance.translate('नवीन नोंद जोडा')),
        onPressed: _showAddRecordDialog,
      ),
      body: Column(
        children: [
          // Legal disclaimer banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.blueGrey.shade50,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: Colors.blueGrey.shade700, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppLanguage.instance.translate(
                      'महत्त्वाची नोंद: नमुना ८ (Form 8) ही केवळ ग्रामपंचायतीची कर आकारणी नोंद असून कायदेशीर मालकी हक्काचा पुरावा (Title Proof) नाही. मालकी हक्कासाठी मिळकत पत्रिका (Property Card / 7-12) भूमि अभिलेख विभागाकडून दिली जाते.',
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.blueGrey.shade900,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Search and Filters
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: AppLanguage.instance.translate('घर क्र. किंवा मालकाच्या नावाने शोधा...'),
                prefixIcon: const Icon(Icons.search_rounded, color: primaryGreen),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear_rounded),
                  onPressed: () {
                    _searchCtrl.clear();
                    _fetchRecords();
                  },
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
              ),
              onSubmitted: (_) => _fetchRecords(),
            ),
          ),

          // Filter chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: _filterTypes.map((type) {
                final isSelected = _selectedType == type;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(type),
                    selected: isSelected,
                    selectedColor: primaryGreen.withValues(alpha: 0.2),
                    checkmarkColor: primaryGreen,
                    labelStyle: TextStyle(
                      color: isSelected ? primaryGreen : Colors.black87,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12,
                    ),
                    onSelected: (val) {
                      setState(() => _selectedType = type);
                      _fetchRecords();
                    },
                  ),
                );
              }).toList(),
            ),
          ),

          // List of records
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: primaryGreen))
                : _records.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.folder_open_rounded, size: 54, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              AppLanguage.instance.translate('कोणतीही नोंद आढळली नाही.'),
                              style: const TextStyle(color: Colors.black54),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchRecords,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                          itemCount: _records.length,
                          itemBuilder: (ctx, i) {
                            final r = _records[i];
                            final isPaid = (r['tax_status']?.toString().toLowerCase() == 'paid');

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              elevation: 1,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: primaryGreen.withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'घर क्र: ${r['property_number'] ?? '-'}',
                                            style: const TextStyle(
                                              color: primaryGreen,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: isPaid
                                                ? Colors.green.shade50
                                                : Colors.red.shade50,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            r['tax_status']?.toString() ?? 'Pending',
                                            style: TextStyle(
                                              color: isPaid
                                                  ? Colors.green.shade800
                                                  : Colors.red.shade800,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      r['owner_name']?.toString() ?? 'मालक / भोगवटादार',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1B3D2F),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'नोंद प्रकार: ${r['record_type'] ?? 'नमुना ८'}',
                                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'वार्षिक कर आकारणी: ₹${r['assessment_amount'] ?? '0.0'}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    if (r['notes'] != null &&
                                        r['notes'].toString().isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'शेरा: ${r['notes']}',
                                        style: const TextStyle(
                                            fontSize: 11, color: Colors.black54),
                                      ),
                                    ],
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
