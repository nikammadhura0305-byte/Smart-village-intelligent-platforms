import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../services/officer_api_service.dart';

class OfficerSchemesManagementScreen extends StatefulWidget {
  const OfficerSchemesManagementScreen({super.key});

  @override
  State<OfficerSchemesManagementScreen> createState() =>
      _OfficerSchemesManagementScreenState();
}

class _OfficerSchemesManagementScreenState
    extends State<OfficerSchemesManagementScreen> {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color primaryGreen = Color(0xFF087A3E);

  List<Map<String, dynamic>> _schemes = [];
  List<Map<String, dynamic>> _beneficiaries = [];
  bool _isLoading = true;
  String _selectedScheme = 'All';

  final List<Map<String, String>> _schemeList = [
    {
      'id': 'pmayg',
      'name': 'प्रधानमंत्री आवास योजना (ग्रामीण)',
      'desc': 'बेघर व कच्च्या घरातील कुटुंबांना पक्के घर (₹१,२०,०००)',
    },
    {
      'id': 'ramai_awas',
      'name': 'रमाई आवास योजना',
      'desc': 'अनुसूचित जाती व नवबौद्ध घटकांसाठी घरकुल योजना (₹१,३०,०००)',
    },
    {
      'id': 'shabari_awas',
      'name': 'शबरी आदिवासी घरकुल योजना',
      'desc': 'अनुसूचित जमाती (ST) कुटुंबांसाठी गृहनिर्माण योजना',
    },
    {
      'id': 'sbm_toilet',
      'name': 'स्वच्छ भारत मिशन (ग्रामीण) शौचालय अनुदान',
      'desc': 'वैयक्तिक घरगुती शौचालय बांधकामासाठी ₹१२,००० अनुदान',
    },
    {
      'id': 'jal_jeevan',
      'name': 'जल जीवन मिशन (हर घर नल से जल)',
      'desc': 'प्रत्येक ग्रामीण कुटुंबाला दरडोई ५५ लिटर गुणवत्तापूर्ण पाणी',
    },
    {
      'id': 'pm_kisan',
      'name': 'पीएम किसान सन्मान निधी व नमो शेतकरी योजना',
      'desc': 'पात्र शेतकरी कुटुंबांना वार्षिक ₹१२,००० थेट बँक खात्यात',
    },
  ];

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    try {
      final s = await OfficerApiService.instance.getOfficerSchemes();
      final b = await OfficerApiService.instance.getBeneficiaries(
        schemeId: _selectedScheme == 'All' ? null : _selectedScheme,
      );
      if (!mounted) return;
      setState(() {
        _schemes = s;
        _beneficiaries = b;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  void _showAddBeneficiaryDialog() {
    final schemeCtrl = TextEditingController(text: 'pmayg');
    final nameCtrl = TextEditingController();
    final aadhaarCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final yearCtrl = TextEditingController(text: '२०२४-२५');
    final detailsCtrl = TextEditingController();
    final statusCtrl = TextEditingController(text: 'Sanctioned');

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppLanguage.instance.translate('नवीन लाभार्थी नोंद जोडा'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: schemeCtrl.text,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('योजना निवडा'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: _schemeList.map((s) {
                  return DropdownMenuItem(
                    value: s['id'],
                    child: Text(s['name']!, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (v) => schemeCtrl.text = v ?? 'pmayg',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('लाभार्थ्याचे पूर्ण नाव'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: aadhaarCtrl,
                keyboardType: TextInputType.number,
                maxLength: 12,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('आधार क्रमांक (शेवटचे ४ अंक महत्त्वाचे)'),
                  hintText: 'उदा. 1234 किंवा पूर्ण 12 अंक',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('मोबाईल क्रमांक (१० अंक)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: yearCtrl,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('मंजूर वर्ष (Sanction Year)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: detailsCtrl,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('लाभाचा तपशील (हप्ता / रक्कम / मंजुरी क्र.)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: statusCtrl.text,
                decoration: InputDecoration(
                  labelText: AppLanguage.instance.translate('स्थिती (Status)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: const [
                  DropdownMenuItem(value: 'Sanctioned', child: Text('Sanctioned (मंजूर)')),
                  DropdownMenuItem(value: 'In Progress', child: Text('In Progress (हप्ता वितरित)')),
                  DropdownMenuItem(value: 'Completed', child: Text('Completed (पूर्ण)')),
                ],
                onChanged: (v) => statusCtrl.text = v ?? 'Sanctioned',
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
              if (nameCtrl.text.trim().isEmpty) return;

              // Automatic privacy masking
              final rawAadhaar = aadhaarCtrl.text.trim();
              final maskedAadhaar = rawAadhaar.length >= 4
                  ? 'XXXX-XXXX-${rawAadhaar.substring(rawAadhaar.length - 4)}'
                  : 'XXXX-XXXX-****';

              final rawPhone = phoneCtrl.text.trim();
              final maskedPhone = rawPhone.length >= 4
                  ? 'XXXXXX${rawPhone.substring(rawPhone.length - 4)}'
                  : 'XXXXXXXXXX';

              Navigator.pop(ctx);
              final messenger = ScaffoldMessenger.of(context);
              try {
                await OfficerApiService.instance.addBeneficiary(
                  schemeId: schemeCtrl.text,
                  beneficiaryName: nameCtrl.text.trim(),
                  maskedAadhaar: maskedAadhaar,
                  maskedPhone: maskedPhone,
                  sanctionYear: yearCtrl.text.trim(),
                  benefitDetails: detailsCtrl.text.trim(),
                  status: statusCtrl.text,
                );
                await _fetchData();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(AppLanguage.instance.translate('लाभार्थी नोंद गोपनीयता नियमानुसार जोडली.')),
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
        title: Text(AppLanguage.instance.translate('शासकीय योजना व लाभार्थी व्यवस्थापन')),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'रिफ्रेश',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchData,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_rounded),
        label: Text(AppLanguage.instance.translate('लाभार्थी जोडा')),
        onPressed: _showAddBeneficiaryDialog,
      ),
      body: Column(
        children: [
          // Privacy protection banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Colors.indigo.shade50,
            child: Row(
              children: [
                Icon(Icons.shield_rounded, color: Colors.indigo.shade700, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppLanguage.instance.translate(
                      'गोपनीयता संरक्षण: नागरिकांचा आधार क्रमांक व मोबाईल क्रमांक सार्वजनिक सुरक्षिततेसाठी स्वयंचलित मास्क (Masked) केला जातो.',
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.indigo.shade900,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Colors.white,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${AppLanguage.instance.translate('सक्रिय योजना')}: ${_schemes.isNotEmpty ? _schemes.length : _schemeList.length}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: primaryGreen),
                ),
                Text(
                  '${AppLanguage.instance.translate('नोंदणीकृत लाभार्थी')}: ${_beneficiaries.length}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1B3D2F)),
                ),
              ],
            ),
          ),

          // Schemes filter bar
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('All Schemes'),
                    selected: _selectedScheme == 'All',
                    selectedColor: primaryGreen.withValues(alpha: 0.2),
                    checkmarkColor: primaryGreen,
                    labelStyle: TextStyle(
                      color: _selectedScheme == 'All' ? primaryGreen : Colors.black87,
                      fontWeight:
                          _selectedScheme == 'All' ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12,
                    ),
                    onSelected: (_) {
                      setState(() => _selectedScheme = 'All');
                      _fetchData();
                    },
                  ),
                ),
                ..._schemeList.map((s) {
                  final isSelected = _selectedScheme == s['id'];
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(s['name']!),
                      selected: isSelected,
                      selectedColor: primaryGreen.withValues(alpha: 0.2),
                      checkmarkColor: primaryGreen,
                      labelStyle: TextStyle(
                        color: isSelected ? primaryGreen : Colors.black87,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        fontSize: 12,
                      ),
                      onSelected: (_) {
                        setState(() => _selectedScheme = s['id']!);
                        _fetchData();
                      },
                    ),
                  );
                }),
              ],
            ),
          ),

          // Beneficiaries list
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: primaryGreen))
                : _beneficiaries.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.people_outline_rounded,
                                size: 54, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              AppLanguage.instance.translate('कोणतीही लाभार्थी नोंद आढळली नाही.'),
                              style: const TextStyle(color: Colors.black54),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchData,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                          itemCount: _beneficiaries.length,
                          itemBuilder: (ctx, i) {
                            final b = _beneficiaries[i];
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
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.green.shade50,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            b['scheme_id']?.toString().toUpperCase() ?? 'SCHEME',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: primaryGreen,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          b['sanction_year']?.toString() ?? '२०२४-२५',
                                          style: const TextStyle(
                                              fontSize: 11, color: Colors.black54),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      b['beneficiary_name']?.toString() ?? 'लाभार्थी नाव',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1B3D2F),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Icon(Icons.credit_card_rounded,
                                            size: 14, color: Colors.blueGrey.shade600),
                                        const SizedBox(width: 4),
                                        Text(
                                          'आधार: ${b['masked_aadhaar'] ?? 'XXXX-XXXX-****'}',
                                          style: const TextStyle(
                                              fontSize: 12, color: Colors.black87),
                                        ),
                                        const SizedBox(width: 14),
                                        Icon(Icons.phone_android_rounded,
                                            size: 14, color: Colors.blueGrey.shade600),
                                        const SizedBox(width: 4),
                                        Text(
                                          'फोन: ${b['masked_phone'] ?? 'XXXXXX****'}',
                                          style: const TextStyle(
                                              fontSize: 12, color: Colors.black87),
                                        ),
                                      ],
                                    ),
                                    if (b['benefit_details'] != null &&
                                        b['benefit_details'].toString().isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        'मंजूर लाभ: ${b['benefit_details']}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.brown.shade800,
                                          fontWeight: FontWeight.w500,
                                        ),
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
