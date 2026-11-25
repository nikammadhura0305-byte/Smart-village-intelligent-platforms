import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../services/officer_api_service.dart';

class OfficerDevelopmentManagementScreen extends StatefulWidget {
  const OfficerDevelopmentManagementScreen({super.key});

  @override
  State<OfficerDevelopmentManagementScreen> createState() =>
      _OfficerDevelopmentManagementScreenState();
}

class _OfficerDevelopmentManagementScreenState
    extends State<OfficerDevelopmentManagementScreen> {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color primaryGreen = Color(0xFF087A3E);

  List<Map<String, dynamic>> _plans = [];
  bool _isLoading = true;
  String _selectedCategory = 'All';

  final List<String> _categories = [
    'All',
    'GPDP (ग्रामविकास आराखडा)',
    'Annual Budget (अंदाजपत्रक)',
    'Income & Expenditure (जमा-खर्च)',
    'Infrastructure (पायाभूत सुविधा)',
  ];

  @override
  void initState() {
    super.initState();
    _fetchPlans();
  }

  Future<void> _fetchPlans() async {
    setState(() => _isLoading = true);
    try {
      final list = await OfficerApiService.instance.getDevelopmentPlans();
      if (!mounted) return;
      setState(() {
        _plans = list;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get _filteredPlans {
    if (_selectedCategory == 'All') return _plans;
    return _plans.where((p) => p['category'] == _selectedCategory).toList();
  }

  void _showAddPlanDialog() {
    final catCtrl = TextEditingController(text: 'GPDP (ग्रामविकास आराखडा)');
    final titleCtrl = TextEditingController();
    final yearCtrl = TextEditingController(text: '२०२४-२५');
    final allocCtrl = TextEditingController();
    final spentCtrl = TextEditingController(text: '0');
    final descCtrl = TextEditingController();
    final statusCtrl = TextEditingController(text: 'In Progress');
    final refCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppLanguage.instance.translate('विकास योजना / जमा-खर्च जोडा'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: catCtrl.text,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('प्रकार (Category)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: const [
                  DropdownMenuItem(
                      value: 'GPDP (ग्रामविकास आराखडा)',
                      child: Text('GPDP (ग्रामविकास आराखडा)')),
                  DropdownMenuItem(
                      value: 'Annual Budget (अंदाजपत्रक)',
                      child: Text('Annual Budget (अंदाजपत्रक)')),
                  DropdownMenuItem(
                      value: 'Income & Expenditure (जमा-खर्च)',
                      child: Text('Income & Expenditure (जमा-खर्च)')),
                  DropdownMenuItem(
                      value: 'Infrastructure (पायाभूत सुविधा)',
                      child: Text('Infrastructure (पायाभूत सुविधा)')),
                ],
                onChanged: (v) => catCtrl.text = v ?? 'GPDP (ग्रामविकास आराखडा)',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('कामाचे / योजनेचे शीर्षक'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: yearCtrl,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('आर्थिक वर्ष (Financial Year)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: allocCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: AppLanguage.instance.translate('मंजूर निधी (₹)'),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: spentCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: AppLanguage.instance.translate('खर्च निधी (₹)'),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: statusCtrl.text,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('कामाची स्थिती (Status)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: const [
                  DropdownMenuItem(value: 'Planning', child: Text('Planning (नियोजन स्तर)')),
                  DropdownMenuItem(value: 'In Progress', child: Text('In Progress (प्रगतीपथावर)')),
                  DropdownMenuItem(value: 'Completed', child: Text('Completed (पूर्ण)')),
                ],
                onChanged: (v) => statusCtrl.text = v ?? 'In Progress',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: refCtrl,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('मासिक सभा ठराव क्र. / प्रशासकीय मंजुरी'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('तपशील / कामाचे स्वरूप'),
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
              if (titleCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              final messenger = ScaffoldMessenger.of(context);
              try {
                await OfficerApiService.instance.createDevelopmentPlan(
                  category: catCtrl.text,
                  title: titleCtrl.text.trim(),
                  financialYear: yearCtrl.text.trim(),
                  allocatedAmount: double.tryParse(allocCtrl.text) ?? 0.0,
                  spentAmount: double.tryParse(spentCtrl.text) ?? 0.0,
                  description: descCtrl.text.trim(),
                  status: statusCtrl.text,
                  officialReference: refCtrl.text.trim(),
                );
                await _fetchPlans();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(AppLanguage.instance.translate('विकास योजना यशस्वीरित्या जोडली.')),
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
        title: Text(AppLanguage.instance.translate('ग्रामविकास व वित्तीय माहिती नियंत्रण')),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'रिफ्रेश',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchPlans,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(AppLanguage.instance.translate('योजना जोडा')),
        onPressed: _showAddPlanDialog,
      ),
      body: Column(
        children: [
          // Filter categories
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: _categories.map((cat) {
                final isSelected = _selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(cat),
                    selected: isSelected,
                    selectedColor: primaryGreen.withValues(alpha: 0.2),
                    checkmarkColor: primaryGreen,
                    labelStyle: TextStyle(
                      color: isSelected ? primaryGreen : Colors.black87,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12,
                    ),
                    onSelected: (val) {
                      setState(() => _selectedCategory = cat);
                    },
                  ),
                );
              }).toList(),
            ),
          ),

          // List of plans
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: primaryGreen))
                : _filteredPlans.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.account_balance_rounded,
                                size: 54, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              AppLanguage.instance.translate('कोणतीही विकास योजना आढळली नाही.'),
                              style: const TextStyle(color: Colors.black54),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchPlans,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                          itemCount: _filteredPlans.length,
                          itemBuilder: (ctx, i) {
                            final p = _filteredPlans[i];
                            final alloc = (p['allocated_amount'] as num?)?.toDouble() ?? 0.0;
                            final spent = (p['spent_amount'] as num?)?.toDouble() ?? 0.0;
                            final progress = alloc > 0 ? (spent / alloc).clamp(0.0, 1.0) : 0.0;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 14),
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
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.blue.shade50,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            p['financial_year']?.toString() ?? '२०२४-२५',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.blue.shade800,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.green.shade50,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            p['status']?.toString() ?? 'In Progress',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: primaryGreen,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      p['title']?.toString() ?? 'विकास काम',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1B3D2F),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'प्रवर्ग: ${p['category'] ?? '-'}',
                                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                                    ),
                                    if (p['official_reference'] != null &&
                                        p['official_reference'].toString().isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        'ठराव / मंजुरी: ${p['official_reference']}',
                                        style: const TextStyle(
                                            fontSize: 11, color: Colors.blueGrey),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('मंजूर: ₹${alloc.toStringAsFixed(0)}',
                                            style: const TextStyle(
                                                fontSize: 12, fontWeight: FontWeight.w600)),
                                        Text('खर्च: ₹${spent.toStringAsFixed(0)}',
                                            style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.orange.shade900)),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: progress,
                                        minHeight: 6,
                                        backgroundColor: Colors.grey.shade200,
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          progress >= 1.0 ? Colors.green : primaryGreen,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        '${(progress * 100).toStringAsFixed(1)}% खर्च',
                                        style: const TextStyle(fontSize: 10, color: Colors.black54),
                                      ),
                                    ),
                                    if (p['description'] != null &&
                                        p['description'].toString().isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        p['description'].toString(),
                                        style: const TextStyle(
                                            fontSize: 11, color: Colors.black87),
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
