import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../widgets/gramsaksham_mark.dart';
import 'login_screen.dart';
import 'register_screen.dart';

class PortalSelectionScreen extends StatelessWidget {
  const PortalSelectionScreen({super.key});

  static const Color darkGreen = Color(0xFF075D35);
  static const Color primaryGreen = Color(0xFF176B50);
  static const Color lightBg = Color(0xFFF4F7F5);

  String _t(String mr, String hi, String en) {
    return AppLanguage.instance.text(mr: mr, hi: hi, en: en);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: lightBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const GramSakshamMark(size: 84),
                  const SizedBox(height: 16),
                  Text(
                    _t('ग्रामसक्षम', 'ग्रामसक्षम', 'GramSaksham'),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: darkGreen,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _t(
                      'स्मार्ट व्हिलेज इंटेलिजन्स प्लॅटफॉर्म',
                      'स्मार्ट विलेज इंटेलिजेंस प्लेटफॉर्म',
                      'Smart Village Intelligence Platform',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF4A6B56),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    _t('कृपया आपला पर्याय निवडा', 'कृपया अपना विकल्प चुनें', 'Please Select Your Portal'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF24332C),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Option 1: Villager / Citizen Portal Card
                  _buildPortalCard(
                    context: context,
                    icon: Icons.person_pin_rounded,
                    title: _t('नागरिक / ग्रामस्थ', 'नागरिक / ग्रामीण', 'Villager / Citizen'),
                    subtitle: _t(
                      'तक्रार नोंदणी, सरकारी दाखले, योजना व गावाचा विकास',
                      'शिकायत पंजीकरण, सरकारी प्रमाण पत्र, योजनाएं एवं गांव विकास',
                      'Grievance redressal, certificates, schemes & village updates',
                    ),
                    badge: _t('सार्वजनिक सेवा', 'जन सेवा', 'Public Services'),
                    accentColor: const Color(0xFF1B5E20),
                    cardColor: Colors.white,
                    borderColor: const Color(0xFFC8E6C9),
                    onLogin: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LoginScreen(portalMode: 'citizen'),
                        ),
                      );
                    },
                    onRegister: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RegisterScreen(
                            selectedLanguage: AppLanguage.instance.language,
                            portalMode: 'citizen',
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 18),

                  // Option 2: Village Officer / Gramsevak Portal Card
                  _buildPortalCard(
                    context: context,
                    icon: Icons.admin_panel_settings_rounded,
                    title: _t('ग्रामसेवक / ग्रामपंचायत अधिकारी', 'ग्रामसेवक / पंचायत अधिकारी', 'Gramsevak / Village Officer'),
                    subtitle: _t(
                      'तक्रार निवारण, दाखले मंजुरी, गाव विकास आराखडा व प्रशासन',
                      'शिकायत निवारण, प्रमाण पत्र स्वीकृति, विकास योजना व प्रशासन',
                      'Grievance resolution, application approval, GPDP & administration',
                    ),
                    badge: _t('प्रशासकीय कार्यकक्ष', 'प्रशासन कक्ष', 'Official Desk'),
                    accentColor: primaryGreen,
                    cardColor: const Color(0xFFE8F5EF),
                    borderColor: const Color(0xFFA5D6A7),
                    onLogin: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LoginScreen(portalMode: 'officer'),
                        ),
                      );
                    },
                    onRegister: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RegisterScreen(
                            selectedLanguage: AppLanguage.instance.language,
                            portalMode: 'officer',
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 28),
                  Text(
                    _t(
                      'टीप: अधिकारी लॉगिनसाठी प्रशासकीय पडताळणी आवश्यक आहे.',
                      'नोट: अधिकारी लॉगिन के लिए प्रशासनिक सत्यापन अनिवार्य है।',
                      'Note: Officer login requires administrative authorization.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPortalCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required String badge,
    required Color accentColor,
    required Color cardColor,
    required Color borderColor,
    required VoidCallback onLogin,
    required VoidCallback onRegister,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accentColor, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1B3B2B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF3B5245),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onLogin,
                  child: Text(
                    _t('लॉगिन', 'लॉगिन', 'Login'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accentColor,
                    side: BorderSide(color: accentColor, width: 1.5),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onRegister,
                  child: Text(
                    _t('नोंदणी / विनंती', 'पंजीकरण', 'Register'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
