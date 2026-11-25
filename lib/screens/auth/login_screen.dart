import '../../app_ui.dart';
import '../../language/app_language.dart';
import '../../widgets/gramsaksham_mark.dart';
import '../../services/auth_api_service.dart';

import 'forgot_password_screen.dart';
import 'register_screen.dart';
import '../home/citizen_home_screen.dart';
import '../officer/officer_dashboard.dart';
import '../officer/officer_village_assignment_screen.dart';

class LoginScreen extends StatefulWidget {
  final String? portalMode;
  const LoginScreen({super.key, this.portalMode});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final identifierController = TextEditingController();
  final passwordController = TextEditingController();

  bool hidePassword = true;
  bool isLoading = false;

  static const Color green = Color(0xFF087A3E);
  static const Color darkGreen = Color(0xFF07552F);

  @override
  void dispose() {
    identifierController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  /// Builds the login payload prepared for FastAPI backend authentication:
  /// POST /api/v1/auth/login with {"identifier": ..., "password": ...}
  Map<String, String> getLoginPayload() {
    return {
      'identifier': identifierController.text.trim(),
      'password': passwordController.text,
    };
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => isLoading = true);

    try {
      final response = await AuthApiService.instance.login(
        identifier: identifierController.text.trim(),
        password: passwordController.text,
      );

      if (!mounted) return;

      final user = response['user'] as Map<String, dynamic>?;
      final role = user?['role']?.toString().toLowerCase() ?? 'villager';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguage.instance.translate('लॉगिन यशस्वी झाले!'),
          ),
          backgroundColor: green,
        ),
      );

      if (role == 'village_officer' || role == 'officer') {
        final dynamic villageId = user?['village_id'];
        if (villageId == null || villageId == 0) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => const OfficerVillageAssignmentScreen(),
            ),
          );
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => OfficerDashboardScreen(),
            ),
          );
        }
      } else if (role == 'admin') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => OfficerDashboardScreen(),
          ),
        );
      } else {
        if (widget.portalMode == 'officer') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLanguage.instance.text(
                  mr: 'हे खाते ग्रामसेवक अधिकारासाठी नाही. नागरिक डॅशबोर्ड सुरू करत आहे.',
                  hi: 'यह खाता अधिकारी नहीं है। नागरिक डैशबोर्ड खोला जा रहा है।',
                  en: 'This account does not have officer privileges. Opening citizen portal.',
                ),
              ),
              backgroundColor: Colors.orange.shade800,
            ),
          );
        }
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const CitizenHomeScreen(),
          ),
        );
      }
    } on AuthApiException catch (e) {
      if (!mounted) return;
      final msg = e.message.toLowerCase().contains('pending') && e.message.toLowerCase().contains('approval')
          ? AppLanguage.instance.text(
              mr: 'ग्रामसेवक नोंदणी प्रशासकाच्या मंजुरीच्या प्रतीक्षेत आहे.',
              hi: 'अधिकारी पंजीकरण प्रशासक की स्वीकृति के लिए लंबित है।',
              en: 'Officer registration is pending administrator approval.',
            )
          : e.message;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('लॉगिन त्रुटी: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/login_background.png',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return const ColoredBox(
                color: Color(0xFFE8F2E8),
              );
            },
          ),
          Container(
            color: Colors.white.withAlpha(65),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 20,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 380,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFE0EBE2)),
                      boxShadow: [
                        BoxShadow(
                          color: darkGreen.withValues(alpha: 0.12),
                          blurRadius: 28,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const GramSakshamMark(size: 66),
                          const SizedBox(height: 12),
                          Text(
                            AppLanguage.instance.translate('ग्रामसक्षम'),
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: darkGreen,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppLanguage.instance.translate('आपले स्वागत आहे'),
                            style: const TextStyle(
                              fontSize: 15,
                              color: darkGreen,
                            ),
                          ),
                          const SizedBox(height: 28),

                          // Identifier field (Email or Mobile Number)
                          TextFormField(
                            controller: identifierController,
                            keyboardType: TextInputType.emailAddress,
                            style: const TextStyle(fontSize: 16),
                            decoration: InputDecoration(
                              labelText: AppLanguage.instance.translate(
                                'ईमेल किंवा मोबाईल नंबर',
                              ),
                              hintText: AppLanguage.instance.translate(
                                'Email or Mobile Number',
                              ),
                              prefixIcon: const Icon(
                                Icons.alternate_email,
                                color: green,
                              ),
                              filled: true,
                              fillColor: const Color(0xFFF2F7F2),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 17,
                                horizontal: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(13),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return AppLanguage.instance.translate(
                                  'ईमेल किंवा 10 अंकी मोबाईल नंबर टाका',
                                );
                              }
                              final trimmed = value.trim();
                              final isEmail = RegExp(
                                r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
                              ).hasMatch(trimmed);
                              final isPhone = RegExp(
                                r'^[6-9][0-9]{9}$',
                              ).hasMatch(trimmed);

                              if (!isEmail && !isPhone) {
                                return AppLanguage.instance.translate(
                                  'योग्य ईमेल किंवा 10 अंकी मोबाईल नंबर टाका',
                                );
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),

                          // Password
                          TextFormField(
                            controller: passwordController,
                            obscureText: hidePassword,
                            style: const TextStyle(fontSize: 16),
                            decoration: InputDecoration(
                              labelText: AppLanguage.instance.translate('पासवर्ड'),
                              hintText: AppLanguage.instance.translate('पासवर्ड'),
                              prefixIcon: const Icon(
                                Icons.lock_outline,
                                color: green,
                              ),
                              suffixIcon: IconButton(
                                onPressed: () {
                                  setState(() {
                                    hidePassword = !hidePassword;
                                  });
                                },
                                icon: Icon(
                                  hidePassword
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                ),
                              ),
                              filled: true,
                              fillColor: const Color(0xFFF2F7F2),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 17,
                                horizontal: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(13),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return AppLanguage.instance.translate(
                                  'पासवर्ड टाका',
                                );
                              }
                              return null;
                            },
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const ForgotPasswordScreen(),
                                  ),
                                );
                              },
                              child: Text(
                                AppLanguage.instance.translate('पासवर्ड विसरलात?'),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: green,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Login button
                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton(
                              onPressed: isLoading ? null : _login,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: green,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: isLoading
                                  ? const SizedBox(
                                      height: 23,
                                      width: 23,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      AppLanguage.instance.translate('Login'),
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Register navigation
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                AppLanguage.instance.translate("Don't have an account?"),
                                style: const TextStyle(fontSize: 13),
                              ),
                              TextButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => RegisterScreen(
                                        selectedLanguage: 'मराठी',
                                        portalMode: widget.portalMode,
                                      ),
                                    ),
                                  );
                                },
                                child: Text(
                                  AppLanguage.instance.translate('Register'),
                                  style: const TextStyle(
                                    color: green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
