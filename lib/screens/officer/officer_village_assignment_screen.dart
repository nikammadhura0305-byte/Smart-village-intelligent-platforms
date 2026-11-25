import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../services/auth_api_service.dart';
import '../../services/location_api_service.dart';
import '../../services/officer_api_service.dart';
import '../auth/login_screen.dart';
import 'officer_dashboard.dart';

class OfficerVillageAssignmentScreen extends StatefulWidget {
  const OfficerVillageAssignmentScreen({super.key});

  @override
  State<OfficerVillageAssignmentScreen> createState() =>
      _OfficerVillageAssignmentScreenState();
}

class _OfficerVillageAssignmentScreenState
    extends State<OfficerVillageAssignmentScreen> {
  final LocationApiService _locationApi = LocationApiService();
  final OfficerApiService _officerApi = OfficerApiService.instance;

  static const Color darkGreen = Color(0xFF1B5E20);
  static const Color green = Color(0xFF2E7D32);
  static const Color lightGreen = Color(0xFFE8F5E9);

  List<String> _districts = [];
  List<String> _talukas = [];
  List<Map<String, dynamic>> _villages = [];

  String? _selectedDistrict;
  String? _selectedTaluka;
  Map<String, dynamic>? _selectedVillage;

  bool _isLoadingLocations = true;
  bool _isLoadingTalukas = false;
  bool _isLoadingVillages = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadDistricts();
  }

  Future<void> _loadDistricts() async {
    setState(() {
      _isLoadingLocations = true;
      _errorMessage = null;
    });

    try {
      final list = await _locationApi.getDistricts();
      if (!mounted) return;
      setState(() {
        _districts = list;
        _isLoadingLocations = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'जिल्हा यादी लोड करण्यास अयशस्वी: $e';
        _isLoadingLocations = false;
      });
    }
  }

  Future<void> _onDistrictChanged(String? district) async {
    if (district == null || district == _selectedDistrict) return;
    setState(() {
      _selectedDistrict = district;
      _selectedTaluka = null;
      _selectedVillage = null;
      _talukas = [];
      _villages = [];
      _isLoadingTalukas = true;
      _errorMessage = null;
    });

    try {
      final list = await _locationApi.getTalukas(district);
      if (!mounted) return;
      setState(() {
        _talukas = list;
        _isLoadingTalukas = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'तालुका यादी लोड करण्यास अयशस्वी: $e';
        _isLoadingTalukas = false;
      });
    }
  }

  Future<void> _onTalukaChanged(String? taluka) async {
    if (taluka == null || taluka == _selectedTaluka) return;
    setState(() {
      _selectedTaluka = taluka;
      _selectedVillage = null;
      _villages = [];
      _isLoadingVillages = true;
      _errorMessage = null;
    });

    try {
      final list = await _locationApi.getVillages(
        district: _selectedDistrict!,
        taluka: taluka,
      );
      if (!mounted) return;
      setState(() {
        _villages = list;
        _isLoadingVillages = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'गाव यादी लोड करण्यास अयशस्वी: $e';
        _isLoadingVillages = false;
      });
    }
  }

  Future<void> _submitAssignment() async {
    if (_selectedVillage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguage.instance.text(
              mr: 'कृपया आपले अधिकृत गाव निवडा.',
              hi: 'कृपया अपना आधिकारिक गांव चुनें।',
              en: 'Please select your assigned village.',
            ),
          ),
          backgroundColor: Colors.orange.shade800,
        ),
      );
      return;
    }

    final villageId = _selectedVillage!['id'];
    if (villageId is! int) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguage.instance.text(
              mr: 'अवैध गाव निवड.',
              hi: 'अमान्य गांव चयन।',
              en: 'Invalid village selected.',
            ),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final res = await _officerApi.assignVillage(
        villageId: villageId,
        district: _selectedDistrict,
        taluka: _selectedTaluka,
      );

      if (!mounted) return;

      if (res['user'] is Map<String, dynamic>) {
        await AuthApiService.instance.saveUserProfile(
          Map<String, dynamic>.from(res['user']),
        );
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguage.instance.text(
              mr: 'गाव पदनिर्देशन यशस्वी झाले! ग्रामसेवक डॅशबोर्ड सुरू होत आहे...',
              hi: 'गांव असाइनमेंट सफल! अधिकारी डैशबोर्ड शुरू हो रहा है...',
              en: 'Village assignment successful! Launching officer dashboard...',
            ),
          ),
          backgroundColor: green,
        ),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const OfficerDashboardScreen(),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.toString().replaceAll('OfficerApiException:', '').trim();
      });
    }
  }

  Future<void> _logout() async {
    await AuthApiService.instance.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F4),
      appBar: AppBar(
        title: Text(
          AppLanguage.instance.text(
            mr: 'अधिकारी गाव पदनिर्देशन',
            hi: 'अधिकारी गांव असाइनमेंट',
            en: 'Officer Village Assignment',
          ),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        elevation: 1,
        actions: [
          IconButton(
            tooltip: AppLanguage.instance.text(
              mr: 'लॉगआउट',
              hi: 'लॉग आउट',
              en: 'Logout',
            ),
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Card(
                elevation: 3,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: Color(0xFFC8E6C9), width: 1.2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: const BoxDecoration(
                            color: lightGreen,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.location_city_rounded,
                            size: 48,
                            color: darkGreen,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppLanguage.instance.text(
                          mr: 'आपल्या कार्यक्षेत्राची नोंद करा',
                          hi: 'अपने अधिकार क्षेत्र का चयन करें',
                          en: 'Select Your Assigned Jurisdiction',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: darkGreen,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppLanguage.instance.text(
                          mr: 'ग्रामसक्षम प्रणालीमध्ये आपल्या ग्रामपंचायतीचा डॅशबोर्ड, नागरिकांच्या तक्रारी व दाखले व्यवस्थापनासाठी आपले अधिकृत गाव निवडणे बंधनकारक आहे.',
                          hi: 'ग्रामसक्षम प्रणाली में अपनी ग्राम पंचायत का डैशबोर्ड, नागरिकों की शिकायतें और प्रमाणपत्र प्रबंधन हेतु अपना आधिकारिक गांव चुनना अनिवार्य है।',
                          en: 'To manage your Gram Panchayat dashboard, complaints and documents, you must select your officially assigned village on first login.',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade700,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 24),

                      if (_errorMessage != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: Colors.red),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: const TextStyle(color: Colors.red, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // District Dropdown
                      Text(
                        AppLanguage.instance.text(
                          mr: '१. जिल्हा निवडा',
                          hi: '१. जिला चुनें',
                          en: '1. Select District',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: darkGreen,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _isLoadingLocations
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(8.0),
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : DropdownButtonFormField<String>(
                              value: _selectedDistrict,
                              isExpanded: true,
                              decoration: _inputDecoration(
                                hint: AppLanguage.instance.text(
                                  mr: 'जिल्हा निवडा',
                                  hi: 'जिला चुनें',
                                  en: 'Choose District',
                                ),
                                icon: Icons.map_outlined,
                              ),
                              items: _districts.map((d) {
                                return DropdownMenuItem(
                                  value: d,
                                  child: Text(d),
                                );
                              }).toList(),
                              onChanged: _onDistrictChanged,
                            ),
                      const SizedBox(height: 18),

                      // Taluka Dropdown
                      Text(
                        AppLanguage.instance.text(
                          mr: '२. तालुका निवडा',
                          hi: '२. तहसील / तालुका चुनें',
                          en: '2. Select Taluka',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: darkGreen,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _isLoadingTalukas
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(8.0),
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : DropdownButtonFormField<String>(
                              value: _selectedTaluka,
                              isExpanded: true,
                              decoration: _inputDecoration(
                                hint: _selectedDistrict == null
                                    ? AppLanguage.instance.text(
                                        mr: 'प्रथम जिल्हा निवडा',
                                        hi: 'पहले जिला चुनें',
                                        en: 'Select district first',
                                      )
                                    : AppLanguage.instance.text(
                                        mr: 'तालुका निवडा',
                                        hi: 'तहसील चुनें',
                                        en: 'Choose Taluka',
                                      ),
                                icon: Icons.apartment_outlined,
                              ),
                              items: _talukas.map((t) {
                                return DropdownMenuItem(
                                  value: t,
                                  child: Text(t),
                                );
                              }).toList(),
                              onChanged: _selectedDistrict == null ? null : _onTalukaChanged,
                            ),
                      const SizedBox(height: 18),

                      // Village Dropdown
                      Text(
                        AppLanguage.instance.text(
                          mr: '३. ग्रामपंचायत / गाव निवडा',
                          hi: '३. ग्राम पंचायत / गांव चुनें',
                          en: '3. Select Village / Gram Panchayat',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: darkGreen,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _isLoadingVillages
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(8.0),
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : DropdownButtonFormField<Map<String, dynamic>>(
                              value: _selectedVillage,
                              isExpanded: true,
                              decoration: _inputDecoration(
                                hint: _selectedTaluka == null
                                    ? AppLanguage.instance.text(
                                        mr: 'प्रथम तालुका निवडा',
                                        hi: 'पहले तहसील चुनें',
                                        en: 'Select taluka first',
                                      )
                                    : AppLanguage.instance.text(
                                        mr: 'आपले गाव निवडा',
                                        hi: 'अपना गांव चुनें',
                                        en: 'Choose Village',
                                      ),
                                icon: Icons.holiday_village_outlined,
                              ),
                              items: _villages.map((v) {
                                return DropdownMenuItem(
                                  value: v,
                                  child: Text(v['name']?.toString() ?? '-'),
                                );
                              }).toList(),
                              onChanged: _selectedTaluka == null
                                  ? null
                                  : (val) {
                                      setState(() {
                                        _selectedVillage = val;
                                      });
                                    },
                            ),
                      const SizedBox(height: 28),

                      // Submit Button
                      SizedBox(
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: (_selectedVillage == null || _isSubmitting)
                              ? null
                              : _submitAssignment,
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check_circle_outline),
                          label: Text(
                            AppLanguage.instance.text(
                              mr: 'पदभार स्वीकारा आणि सुरू करा',
                              hi: 'पदभार स्वीकारें और शुरू करें',
                              en: 'Accept Charge & Enter Dashboard',
                            ),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: green,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: green, size: 22),
      filled: true,
      fillColor: const Color(0xFFF9FAF9),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFCFD8DC)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFCFD8DC)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: green, width: 1.8),
      ),
    );
  }
}
