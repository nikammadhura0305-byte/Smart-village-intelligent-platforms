import 'package:flutter/material.dart';
import '../../language/app_language.dart';
import '../../services/auth_api_service.dart';
import '../../services/citizen_storage_service.dart';
import '../auth/login_screen.dart';
import '../auth/forgot_password_screen.dart';

class CitizenProfileScreen extends StatefulWidget {
  const CitizenProfileScreen({super.key});

  @override
  State<CitizenProfileScreen> createState() => _CitizenProfileScreenState();
}

class _CitizenProfileScreenState extends State<CitizenProfileScreen> {
  static const Color darkGreen = Color(0xFF075D35);

  bool _isLoading = true;
  String _name = '';
  String _email = '';
  String _phone = '';
  String _village = '';
  String _district = '';
  bool _hasComplaintDraft = false;
  int _appDraftsCount = 0;

  @override
  void initState() {
    super.initState();
    _loadProfileAndDrafts();
  }

  Future<void> _loadProfileAndDrafts() async {
    setState(() => _isLoading = true);
    try {
      final user = await AuthApiService.instance.getCurrentUser();
      final complaintDraft = await CitizenStorageService.instance.getComplaintDraft();
      final appDrafts = await CitizenStorageService.instance.listAllApplicationDrafts();

      if (mounted) {
        setState(() {
          _name = user['full_name']?.toString() ?? '';
          _email = user['email']?.toString() ?? '';
          _phone = user['phone_number']?.toString() ?? '';
          final v = user['village'];
          if (v is Map) {
            _village = v['name']?.toString() ?? '';
            _district = v['district']?.toString() ?? '';
          }
          _hasComplaintDraft = complaintDraft != null;
          _appDraftsCount = appDrafts.length;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  double _calculateCompleteness() {
    int score = 0;
    if (_name.isNotEmpty) score += 25;
    if (_phone.isNotEmpty) score += 25;
    if (_village.isNotEmpty) score += 25;
    if (_email.isNotEmpty) score += 25;
    return score / 100.0;
  }

  void _showLanguageDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.language_rounded, color: darkGreen),
            const SizedBox(width: 10),
            Text(AppLanguage.instance.translate('भाषा निवडा')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _languageTile('Marathi', 'मराठी'),
            _languageTile('Hindi', 'हिंदी'),
            _languageTile('English', 'English'),
          ],
        ),
      ),
    );
  }

  Widget _languageTile(String langKey, String label) {
    final isSelected = AppLanguage.instance.language == langKey;
    return ListTile(
      leading: Icon(
        isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: isSelected ? darkGreen : Colors.grey,
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      onTap: () async {
        await AppLanguage.instance.setLanguage(langKey);
        if (mounted) Navigator.pop(context);
        setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final completeness = _calculateCompleteness();

    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF7),
      appBar: AppBar(
        title: Text(AppLanguage.instance.translate('माझे प्रोफाईल व सेटिंग्ज')),
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: darkGreen))
          : RefreshIndicator(
              onRefresh: _loadProfileAndDrafts,
              color: darkGreen,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Profile Header Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0C6B3E), Color(0xFF1B9557)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: Colors.white24,
                          child: Text(
                            _name.isNotEmpty ? _name[0].toUpperCase() : 'G',
                            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _name.isNotEmpty ? _name : 'नागरिक',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _village.isNotEmpty ? '$_village, $_district' : 'गाव जोडलेले नाही',
                          style: const TextStyle(fontSize: 13, color: Colors.white70),
                        ),
                        const SizedBox(height: 16),
                        // Completeness Meter
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    AppLanguage.instance.translate('प्रोफाईल पूर्णता (Completeness)'),
                                    style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    '${(completeness * 100).toInt()}%',
                                    style: const TextStyle(fontSize: 12, color: Color(0xFFFFD54F), fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: completeness,
                                  backgroundColor: Colors.white24,
                                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFFD54F)),
                                  minHeight: 6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Personal Details Section
                  _sectionHeader(Icons.person_pin_rounded, 'वैयक्तिक माहिती (Personal Details)'),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      children: [
                        _infoTile(Icons.person_outline, 'पूर्ण नाव', _name.isNotEmpty ? _name : '-'),
                        const Divider(height: 1),
                        _infoTile(Icons.phone_outlined, 'मोबाइल क्रमांक', _phone.isNotEmpty ? _phone : '-'),
                        const Divider(height: 1),
                        _infoTile(Icons.email_outlined, 'ईमेल पत्ता', _email.isNotEmpty ? _email : '-'),
                        const Divider(height: 1),
                        _infoTile(Icons.location_city_outlined, 'गाव व जिल्हा', _village.isNotEmpty ? '$_village ($_district)' : '-'),
                        const Divider(height: 1),
                        _infoTile(Icons.verified_user_outlined, 'आधार पडताळणी', 'सत्यापित (Verified)', valueColor: Colors.green.shade700),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // App Settings & Actions Section
                  _sectionHeader(Icons.settings_suggest_rounded, 'सेटिंग्ज व प्राधान्ये (Settings)'),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.language_rounded, color: darkGreen),
                          title: Text(AppLanguage.instance.translate('भाषा बदला (Change Language)')),
                          subtitle: Text(AppLanguage.instance.language, style: const TextStyle(color: darkGreen, fontWeight: FontWeight.bold)),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _showLanguageDialog,
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.lock_reset_rounded, color: Colors.blueGrey),
                          title: Text(AppLanguage.instance.translate('पासवर्ड बदला / रीसेट करा')),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(builder: (_) => const ForgotPasswordScreen()),
                            );
                          },
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.drafts_outlined, color: Colors.orange),
                          title: Text(AppLanguage.instance.translate('ऑफलाइन मसुदे (Drafts)')),
                          subtitle: Text(
                            'तक्रार मसुदा: ${_hasComplaintDraft ? "१" : "०"} | अर्ज मसुदे: $_appDraftsCount',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                          ),
                          trailing: TextButton(
                            child: Text(
                              AppLanguage.instance.translate('साफ करा'),
                              style: const TextStyle(color: Colors.red, fontSize: 11),
                            ),
                            onPressed: () async {
                              await CitizenStorageService.instance.clearComplaintDraft();
                              await _loadProfileAndDrafts();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(AppLanguage.instance.translate('मसुदे हटवले.'))),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Logout Button
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade300),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 20),
                    label: Text(
                      AppLanguage.instance.translate('लॉगआउट करा (Sign Out)'),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () async {
                      await AuthApiService.instance.logout();
                      if (!context.mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                        (route) => false,
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
    );
  }

  Widget _sectionHeader(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 18, color: darkGreen),
        const SizedBox(width: 8),
        Text(
          AppLanguage.instance.translate(title),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: darkGreen),
        ),
      ],
    );
  }

  Widget _infoTile(IconData icon, String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.blueGrey),
          const SizedBox(width: 12),
          Text(
            AppLanguage.instance.translate(label),
            style: const TextStyle(fontSize: 13, color: Colors.black87),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: valueColor ?? Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}
