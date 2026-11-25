import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../services/officer_api_service.dart';

class OfficerVillageProfileScreen extends StatefulWidget {
  const OfficerVillageProfileScreen({super.key});

  @override
  State<OfficerVillageProfileScreen> createState() =>
      _OfficerVillageProfileScreenState();
}

class _OfficerVillageProfileScreenState
    extends State<OfficerVillageProfileScreen> {
  static const Color darkGreen = Color(0xFF075D35);
  static const Color primaryGreen = Color(0xFF087A3E);

  bool _isLoading = true;
  bool _isSaving = false;

  final TextEditingController _popCtrl = TextEditingController();
  final TextEditingController _householdsCtrl = TextEditingController();
  final TextEditingController _farmersCtrl = TextEditingController();
  final TextEditingController _schoolsCtrl = TextEditingController();
  final TextEditingController _anganwadiCtrl = TextEditingController();
  final TextEditingController _waterCtrl = TextEditingController();
  final TextEditingController _roadCtrl = TextEditingController();
  final TextEditingController _sanitationCtrl = TextEditingController();
  final TextEditingController _electricityCtrl = TextEditingController();
  final TextEditingController _projectsCtrl = TextEditingController();
  final TextEditingController _sourceCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _popCtrl.dispose();
    _householdsCtrl.dispose();
    _farmersCtrl.dispose();
    _schoolsCtrl.dispose();
    _anganwadiCtrl.dispose();
    _waterCtrl.dispose();
    _roadCtrl.dispose();
    _sanitationCtrl.dispose();
    _electricityCtrl.dispose();
    _projectsCtrl.dispose();
    _sourceCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    try {
      final p = await OfficerApiService.instance.getVillageProfile();
      if (!mounted) return;
      setState(() {
        _popCtrl.text = p['population']?.toString() ?? '३,४५०';
        _householdsCtrl.text = p['households']?.toString() ?? '६८०';
        _farmersCtrl.text = p['farmers_count']?.toString() ?? '४२०';
        _schoolsCtrl.text = p['schools_count']?.toString() ?? '२ (प्राथमिक व माध्यमिक)';
        _anganwadiCtrl.text = p['anganwadi_count']?.toString() ?? '३ केंद्र';
        _waterCtrl.text = p['drinking_water']?.toString() ??
            'जल जीवन मिशन अंतर्गत नळ पाणीपुरवठा योजना कार्यान्वित';
        _roadCtrl.text = p['road_condition']?.toString() ??
            '८०% डांबरी व सिमेंट काँक्रीट रस्ते पूर्ण';
        _sanitationCtrl.text = p['sanitation_status']?.toString() ??
            '१००% हागणदारीमुक्त (ODF Plus), भूमिगत गटार योजना सुरू';
        _electricityCtrl.text = p['electricity']?.toString() ??
            '२४ तास घरगुती वीज व कृषी पंपांना सौर ऊर्जा जोडणी';
        _projectsCtrl.text = p['development_projects']?.toString() ??
            'ग्रामपंचायत डिजिटल सेवा केंद्र, स्मशानभूमी सुशोभीकरण, जलसंधारण बंधारे';
        _sourceCtrl.text = p['source']?.toString() ?? 'ग्रामपंचायत कार्यालयीन सर्वेक्षण २०२४-२५';
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveProfile() async {
    setState(() => _isSaving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await OfficerApiService.instance.updateVillageProfile(
        population: _popCtrl.text.trim(),
        households: _householdsCtrl.text.trim(),
        farmersCount: _farmersCtrl.text.trim(),
        schoolsCount: _schoolsCtrl.text.trim(),
        anganwadiCount: _anganwadiCtrl.text.trim(),
        drinkingWater: _waterCtrl.text.trim(),
        roadCondition: _roadCtrl.text.trim(),
        sanitationStatus: _sanitationCtrl.text.trim(),
        electricity: _electricityCtrl.text.trim(),
        developmentProjects: _projectsCtrl.text.trim(),
        source: _sourceCtrl.text.trim(),
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(AppLanguage.instance.translate('गाव प्रोफाइल व आकडेवारी यशस्वीरित्या अद्ययावत केली.')),
          backgroundColor: primaryGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    IconData? icon,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: AppLanguage.instance.translate(label),
          prefixIcon: icon != null ? Icon(icon, color: primaryGreen, size: 20) : null,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: primaryGreen, width: 1.5),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      appBar: AppBar(
        title: Text(AppLanguage.instance.translate('गाव प्रोफाइल व सुविधा अद्ययावतीकरण')),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'रिफ्रेश',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadProfile,
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryGreen,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.check_circle_rounded),
          label: Text(
            AppLanguage.instance.translate('बदल जतन करा व प्रकाशित करा'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          onPressed: _isSaving ? null : _saveProfile,
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryGreen))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Info header card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.verified_rounded, color: primaryGreen, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          AppLanguage.instance.translate(
                            'येथे अद्ययावत केलेली माहिती थेट नागरिकांच्या डॅशबोर्डवरील "गाव प्रोफाइल व सुविधा" मध्ये अधिकृत शासकीय आकडेवारी म्हणून प्रदर्शित केली जाते.',
                          ),
                          style: TextStyle(fontSize: 12, color: Colors.green.shade900),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Text(
                  AppLanguage.instance.translate('मूलभूत लोकसंख्या व सामाजिक आकडेवारी'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1B3D2F),
                  ),
                ),
                const SizedBox(height: 12),
                _buildField(
                  controller: _popCtrl,
                  label: 'एकूण लोकसंख्या (Total Population)',
                  icon: Icons.people_alt_rounded,
                ),
                _buildField(
                  controller: _householdsCtrl,
                  label: 'एकूण कुटुंबे (Total Households)',
                  icon: Icons.home_rounded,
                ),
                _buildField(
                  controller: _farmersCtrl,
                  label: 'शेतकरी संख्या (Farmers Count)',
                  icon: Icons.agriculture_rounded,
                ),
                _buildField(
                  controller: _schoolsCtrl,
                  label: 'शाळा (Schools / Colleges)',
                  icon: Icons.school_rounded,
                ),
                _buildField(
                  controller: _anganwadiCtrl,
                  label: 'अंगणवाड्या (Anganwadi Centres)',
                  icon: Icons.child_care_rounded,
                ),

                const SizedBox(height: 10),
                Text(
                  AppLanguage.instance.translate('पायाभूत सुविधा व स्थिती'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1B3D2F),
                  ),
                ),
                const SizedBox(height: 12),
                _buildField(
                  controller: _waterCtrl,
                  label: 'पिण्याचे पाणी पुरवठा स्थिती',
                  icon: Icons.water_drop_rounded,
                  maxLines: 2,
                ),
                _buildField(
                  controller: _roadCtrl,
                  label: 'रस्ते व वाहतूक जोडणी',
                  icon: Icons.add_road_rounded,
                  maxLines: 2,
                ),
                _buildField(
                  controller: _sanitationCtrl,
                  label: 'स्वच्छता व सांडपाणी व्यवस्थापन',
                  icon: Icons.cleaning_services_rounded,
                  maxLines: 2,
                ),
                _buildField(
                  controller: _electricityCtrl,
                  label: 'वीज पुरवठा व सौर ऊर्जा',
                  icon: Icons.bolt_rounded,
                  maxLines: 2,
                ),
                _buildField(
                  controller: _projectsCtrl,
                  label: 'सद्यस्थितीतील प्रमुख विकास प्रकल्प',
                  icon: Icons.construction_rounded,
                  maxLines: 3,
                ),
                _buildField(
                  controller: _sourceCtrl,
                  label: 'माहितीचा स्रोत व सर्वेक्षण वर्ष',
                  icon: Icons.source_rounded,
                ),
                const SizedBox(height: 30),
              ],
            ),
    );
  }
}
