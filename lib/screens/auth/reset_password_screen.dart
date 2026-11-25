import 'dart:async';
import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../services/auth_api_service.dart';
import '../../widgets/gramsaksham_mark.dart';
import 'login_screen.dart';

class ResetPasswordScreen extends StatefulWidget {
  final String? email;
  final String? identifier;
  final String? channel;
  final String? maskedRecipient;

  const ResetPasswordScreen({
    super.key,
    this.email,
    this.identifier,
    this.channel,
    this.maskedRecipient,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _hidePassword = true;
  bool _hideConfirmPassword = true;
  bool _isLoading = false;
  bool _isResending = false;

  int _resendCooldown = 60;
  Timer? _cooldownTimer;

  String? _maskedRecipient;

  static const Color green = Color(0xFF087A3E);
  static const Color darkGreen = Color(0xFF07552F);

  String get _effectiveIdentifier {
    final raw = widget.identifier ?? widget.email ?? '';
    return raw.trim();
  }

  String get _effectiveChannel {
    if (widget.channel != null && widget.channel!.isNotEmpty) {
      return widget.channel!;
    }
    return _effectiveIdentifier.contains('@') ? 'email' : 'sms';
  }

  @override
  void initState() {
    super.initState();
    _maskedRecipient = widget.maskedRecipient;
    _startCooldown(60);
  }

  @override
  void dispose() {
    _otpController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldown([int seconds = 60]) {
    setState(() => _resendCooldown = seconds);
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown--);
      }
    });
  }

  Future<void> _resendOtp() async {
    if (_resendCooldown > 0 || _isResending) return;

    setState(() => _isResending = true);

    try {
      final response = await AuthApiService.instance.forgotPassword(
        _effectiveIdentifier,
        channel: _effectiveChannel,
      );

      _startCooldown(60);

      if (!mounted) return;

      final updatedMasked = response['recipient_masked']?.toString();
      if (updatedMasked != null && updatedMasked.isNotEmpty) {
        setState(() => _maskedRecipient = updatedMasked);
      }

      final message = response['message']?.toString() ??
          AppLanguage.instance.translate('नवीन OTP पाठवला गेला आहे.');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: green,
          duration: const Duration(seconds: 4),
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
    } catch (_) {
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
        setState(() => _isResending = false);
      }
    }
  }

  Future<void> _submitReset() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final response = await AuthApiService.instance.resetPassword(
        email: _effectiveIdentifier,
        otp: _otpController.text.trim(),
        newPassword: _passwordController.text,
      );

      if (!mounted) return;

      final message = response['message']?.toString() ??
          AppLanguage.instance.translate(
            'पासवर्ड यशस्वीरित्या बदलला आहे. आता आपण लॉगिन करू शकता.',
          );

      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          icon: const Icon(
            Icons.check_circle_rounded,
            color: green,
            size: 54,
          ),
          title: Text(
            AppLanguage.instance.translate('पासवर्ड यशस्वीरित्या बदलला!'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, height: 1.4),
          ),
          actions: [
            Center(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 36,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LoginScreen(),
                    ),
                    (route) => false,
                  );
                },
                child: Text(
                  AppLanguage.instance.translate('लॉगिन करा'),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ],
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
    } catch (_) {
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
        final isSms = _effectiveChannel == 'sms';
        final displayRecipient = _maskedRecipient != null && _maskedRecipient!.isNotEmpty
            ? (isSms ? '+91 $_maskedRecipient' : _maskedRecipient!)
            : (isSms ? '+91 $_effectiveIdentifier' : _effectiveIdentifier);

        return Scaffold(
          backgroundColor: const Color(0xFFF4F8F5),
          appBar: AppBar(
            backgroundColor: darkGreen,
            foregroundColor: Colors.white,
            elevation: 0,
            title: Text(
              AppLanguage.instance.translate('पासवर्ड रीसेट करा'),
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
                              AppLanguage.instance.translate('नवीन पासवर्ड सेट करा'),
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
                                'आपल्या खात्यावर पाठवलेला 6-अंकी OTP टाका आणि नवीन पासवर्ड तयार करा.',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade700,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Recipient Info Badge with Edit Option
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF5EE),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFD0E5D7)),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isSms ? Icons.sms_outlined : Icons.email_outlined,
                                    size: 20,
                                    color: darkGreen,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppLanguage.instance.translate('OTP पाठवला आहे:'),
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                        Text(
                                          displayRecipient,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: darkGreen,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => Navigator.pop(context),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 15,
                                      color: green,
                                    ),
                                    label: Text(
                                      AppLanguage.instance.translate('बदला'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: green,
                                      ),
                                    ),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Form Card
                            Container(
                              padding: const EdgeInsets.all(22),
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
                                  // OTP Field Header with Resend Button
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        AppLanguage.instance.translate('6-अंकी OTP'),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF263B30),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: _resendCooldown > 0 || _isResending
                                            ? null
                                            : _resendOtp,
                                        borderRadius: BorderRadius.circular(6),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                            vertical: 2,
                                          ),
                                          child: _isResending
                                              ? const SizedBox(
                                                  height: 14,
                                                  width: 14,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: green,
                                                  ),
                                                )
                                              : Text(
                                                  _resendCooldown > 0
                                                      ? '${AppLanguage.instance.translate('पुन्हा पाठवा')} ($_resendCooldown s)'
                                                      : AppLanguage.instance.translate('पुन्हा पाठवा'),
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: _resendCooldown > 0
                                                        ? Colors.grey.shade500
                                                        : green,
                                                  ),
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _otpController,
                                    keyboardType: TextInputType.number,
                                    maxLength: 6,
                                    style: const TextStyle(
                                      letterSpacing: 4,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                    decoration: InputDecoration(
                                      counterText: '',
                                      hintText: '123456',
                                      hintStyle: TextStyle(
                                        letterSpacing: 4,
                                        color: Colors.grey.shade400,
                                      ),
                                      prefixIcon: const Icon(
                                        Icons.pin_outlined,
                                        color: green,
                                      ),
                                      filled: true,
                                      fillColor: const Color(0xFFF9FCFA),
                                    ),
                                    validator: (val) {
                                      if (val == null || val.trim().isEmpty) {
                                        return AppLanguage.instance.translate(
                                          'कृपया 6-अंकी OTP टाका',
                                        );
                                      }
                                      final trimmed = val.trim();
                                      if (trimmed.length != 6 ||
                                          !RegExp(r'^\d{6}$').hasMatch(trimmed)) {
                                        return AppLanguage.instance.translate(
                                          'OTP बरोबर 6 अंकांचा असावा',
                                        );
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 18),

                                  // New Password Field
                                  Text(
                                    AppLanguage.instance.translate('नवीन पासवर्ड'),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF263B30),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _passwordController,
                                    obscureText: _hidePassword,
                                    decoration: InputDecoration(
                                      hintText: AppLanguage.instance
                                          .translate('किमान 8 अक्षरे'),
                                      prefixIcon: const Icon(
                                        Icons.lock_outline,
                                        color: green,
                                      ),
                                      filled: true,
                                      fillColor: const Color(0xFFF9FCFA),
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _hidePassword
                                              ? Icons.visibility_off
                                              : Icons.visibility,
                                          color: Colors.grey,
                                        ),
                                        onPressed: () => setState(
                                          () => _hidePassword = !_hidePassword,
                                        ),
                                      ),
                                    ),
                                    validator: (val) {
                                      if (val == null || val.isEmpty) {
                                        return AppLanguage.instance.translate(
                                          'पासवर्ड टाका',
                                        );
                                      }
                                      if (val.length < 8) {
                                        return AppLanguage.instance.translate(
                                          'पासवर्ड किमान 8 अक्षरांचा असावा',
                                        );
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 18),

                                  // Confirm Password Field
                                  Text(
                                    AppLanguage.instance.translate('पासवर्ड पुन्हा टाका'),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF263B30),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _confirmPasswordController,
                                    obscureText: _hideConfirmPassword,
                                    decoration: InputDecoration(
                                      hintText: AppLanguage.instance
                                          .translate('पासवर्ड पुन्हा टाका'),
                                      prefixIcon: const Icon(
                                        Icons.lock_reset_outlined,
                                        color: green,
                                      ),
                                      filled: true,
                                      fillColor: const Color(0xFFF9FCFA),
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _hideConfirmPassword
                                              ? Icons.visibility_off
                                              : Icons.visibility,
                                          color: Colors.grey,
                                        ),
                                        onPressed: () => setState(
                                          () => _hideConfirmPassword =
                                              !_hideConfirmPassword,
                                        ),
                                      ),
                                    ),
                                    validator: (val) {
                                      if (val == null || val.isEmpty) {
                                        return AppLanguage.instance.translate(
                                          'पासवर्ड पुन्हा टाका',
                                        );
                                      }
                                      if (val != _passwordController.text) {
                                        return AppLanguage.instance.translate(
                                          'दोन्ही पासवर्ड जुळत नाहीत',
                                        );
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 24),

                                  // Submit Button
                                  SizedBox(
                                    width: double.infinity,
                                    height: 50,
                                    child: ElevatedButton(
                                      onPressed:
                                          _isLoading ? null : _submitReset,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: green,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                      child: _isLoading
                                          ? const SizedBox(
                                              height: 22,
                                              width: 22,
                                              child:
                                                  CircularProgressIndicator(
                                                color: Colors.white,
                                                strokeWidth: 2.5,
                                              ),
                                            )
                                          : Text(
                                              AppLanguage.instance.translate(
                                                'पासवर्ड बदला',
                                              ),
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
                                onPressed: () {
                                  Navigator.pushAndRemoveUntil(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const LoginScreen(),
                                    ),
                                    (route) => false,
                                  );
                                },
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  size: 18,
                                  color: green,
                                ),
                                label: Text(
                                  AppLanguage.instance.translate(
                                    'लॉगिन पृष्ठावर परत जा',
                                  ),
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
}
