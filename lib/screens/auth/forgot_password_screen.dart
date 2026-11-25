import 'dart:async';
import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../services/auth_api_service.dart';
import '../../widgets/gramsaksham_mark.dart';
import 'reset_password_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();

  // Selected delivery channel: 'email' or 'sms'
  String _selectedChannel = 'email';

  bool _isLoading = false;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;

  static const Color green = Color(0xFF087A3E);
  static const Color darkGreen = Color(0xFF07552F);

  @override
  void dispose() {
    _emailController.dispose();
    _phoneController.dispose();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldown([int seconds = 60]) {
    setState(() => _cooldownSeconds = seconds);
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  Future<void> _requestOtp() async {
    if (!_formKey.currentState!.validate()) return;
    if (_cooldownSeconds > 0) return;

    setState(() => _isLoading = true);

    final identifier = _selectedChannel == 'email'
        ? _emailController.text.trim()
        : _phoneController.text.trim();

    try {
      final response = await AuthApiService.instance.forgotPassword(
        identifier,
        channel: _selectedChannel,
      );

      _startCooldown(60);

      if (!mounted) return;

      final message = response['message']?.toString() ??
          AppLanguage.instance.translate('OTP यशस्वीरित्या पाठवला आहे.');
      final maskedRecipient = response['recipient_masked']?.toString();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: green,
          duration: const Duration(seconds: 4),
        ),
      );

      // Navigate to OTP verification & password reset screen
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ResetPasswordScreen(
            identifier: identifier,
            channel: _selectedChannel,
            maskedRecipient: maskedRecipient,
          ),
        ),
      );
    } on AuthApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguage.instance.translate(
              'सर्व्हरशी संपर्क होऊ शकला नाही. आपले इंटरनेट कनेक्शन तपासा.',
            ),
          ),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppLanguage.instance,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFFF4F8F5),
          appBar: AppBar(
            backgroundColor: darkGreen,
            foregroundColor: Colors.white,
            elevation: 0,
            title: Text(
              AppLanguage.instance.translate('पासवर्ड विसरलात?'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          body: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/login_background.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const ColoredBox(color: Color(0xFFF4F8F5)),
                ),
              ),
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.white.withValues(alpha: 0.88),
                ),
              ),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 450),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Center(child: GramSakshamMark(size: 64)),
                            const SizedBox(height: 18),
                            Text(
                              AppLanguage.instance.translate('पासवर्ड रीसेट करा'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: darkGreen,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              AppLanguage.instance.translate(
                                'आपला नोंदणीकृत ईमेल किंवा मोबाईल नंबर निवडा. आम्ही पडताळणीसाठी 6-अंकी OTP पाठवू.',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade700,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 22),

                            // Channel Selection Tabs (Email vs Mobile SMS)
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF5EE),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFD0E5D7)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _channelTab(
                                      id: 'email',
                                      label: 'ईमेल द्वारे',
                                      icon: Icons.email_outlined,
                                    ),
                                  ),
                                  Expanded(
                                    child: _channelTab(
                                      id: 'sms',
                                      label: 'मोबाईल SMS द्वारे',
                                      icon: Icons.sms_outlined,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Input card
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFFDCE8DF),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppLanguage.instance.translate(
                                      _selectedChannel == 'email'
                                          ? 'नोंदणीकृत ईमेल पत्ता'
                                          : 'नोंदणीकृत मोबाईल नंबर',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF263B30),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  if (_selectedChannel == 'email')
                                    TextFormField(
                                      controller: _emailController,
                                      keyboardType: TextInputType.emailAddress,
                                      decoration: InputDecoration(
                                        hintText: AppLanguage.instance.translate(
                                          'उदा. citizen@example.com',
                                        ),
                                        prefixIcon: const Icon(
                                          Icons.email_outlined,
                                          color: green,
                                        ),
                                        filled: true,
                                        fillColor: const Color(0xFFF9FCFA),
                                      ),
                                      validator: (val) {
                                        if (val == null || val.trim().isEmpty) {
                                          return AppLanguage.instance.translate(
                                            'कृपया ईमेल पत्ता टाका',
                                          );
                                        }
                                        final trimmed = val.trim();
                                        final emailRegex = RegExp(
                                          r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
                                        );
                                        if (!emailRegex.hasMatch(trimmed)) {
                                          return AppLanguage.instance.translate(
                                            'योग्य ईमेल पत्ता प्रविष्ट करा',
                                          );
                                        }
                                        return null;
                                      },
                                    )
                                  else
                                    TextFormField(
                                      controller: _phoneController,
                                      keyboardType: TextInputType.phone,
                                      maxLength: 10,
                                      decoration: InputDecoration(
                                        counterText: '',
                                        prefixText: '+91 ',
                                        prefixStyle: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: darkGreen,
                                        ),
                                        hintText: '9876543210',
                                        prefixIcon: const Icon(
                                          Icons.phone_android_rounded,
                                          color: green,
                                        ),
                                        filled: true,
                                        fillColor: const Color(0xFFF9FCFA),
                                      ),
                                      validator: (val) {
                                        if (val == null || val.trim().isEmpty) {
                                          return AppLanguage.instance.translate(
                                            'कृपया १०-अंकी मोबाईल नंबर टाका',
                                          );
                                        }
                                        final trimmed = val.trim();
                                        if (!RegExp(r'^[6-9]\d{9}$').hasMatch(trimmed)) {
                                          return AppLanguage.instance.translate(
                                            'योग्य १०-अंकी भारतीय मोबाईल नंबर प्रविष्ट करा',
                                          );
                                        }
                                        return null;
                                      },
                                    ),
                                  const SizedBox(height: 22),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 50,
                                    child: ElevatedButton(
                                      onPressed: _isLoading || _cooldownSeconds > 0
                                          ? null
                                          : _requestOtp,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: green,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                      ),
                                      child: _isLoading
                                          ? const SizedBox(
                                              height: 22,
                                              width: 22,
                                              child: CircularProgressIndicator(
                                                color: Colors.white,
                                                strokeWidth: 2.5,
                                              ),
                                            )
                                          : Text(
                                              _cooldownSeconds > 0
                                                  ? '${AppLanguage.instance.translate('पुन्हा पाठवा')} ($_cooldownSeconds s)'
                                                  : AppLanguage.instance.translate('OTP पाठवा'),
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 22),
                            Center(
                              child: TextButton.icon(
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.arrow_back_rounded,
                                    size: 18, color: green),
                                label: Text(
                                  AppLanguage.instance
                                      .translate('लॉगिन पृष्ठावर परत जा'),
                                  style: const TextStyle(
                                    color: green,
                                    fontWeight: FontWeight.bold,
                                  ),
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
            ],
          ),
        );
      },
    );
  }

  Widget _channelTab({
    required String id,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _selectedChannel == id;
    return InkWell(
      onTap: () {
        if (_selectedChannel != id) {
          setState(() {
            _selectedChannel = id;
            _formKey.currentState?.reset();
          });
        }
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? darkGreen : Colors.grey.shade600,
            ),
            const SizedBox(width: 6),
            Text(
              AppLanguage.instance.translate(label),
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? darkGreen : Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
