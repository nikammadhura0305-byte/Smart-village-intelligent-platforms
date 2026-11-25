import '../../app_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../language/app_language.dart';
import '../../services/location_api_service.dart';
import '../../services/auth_api_service.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  final String selectedLanguage;
  final String? portalMode;

  const RegisterScreen({
    super.key,
    this.selectedLanguage = 'मराठी',
    this.portalMode,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final mobileController = TextEditingController();
  final villageController = TextEditingController();
  final districtController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  final LocationApiService locationService = LocationApiService();
  final AuthApiService authApiService = AuthApiService();

  bool hidePassword = true;
  bool hideConfirmPassword = true;
  bool isLoading = false;

  List<String> districts = [];
  List<String> talukas = [];
  List<Map<String, dynamic>> villages = [];

  String? selectedDistrict;
  String? selectedTaluka;
  int? selectedVillageId;

  bool isLoadingDistricts = false;
  bool isLoadingTalukas = false;
  bool isLoadingVillages = false;

  String? locationError;

  static const Color green = Color(0xFF087A3E);
  static const Color darkGreen = Color(0xFF07552F);

  @override
  void initState() {
    super.initState();
    _loadDistricts();
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    mobileController.dispose();
    villageController.dispose();
    districtController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  // Load districts from FastAPI
  Future<void> _loadDistricts() async {
    setState(() {
      isLoadingDistricts = true;
      locationError = null;
    });

    try {
      final result = await locationService.getDistricts();

      if (!mounted) return;

      setState(() {
        districts = result;
        isLoadingDistricts = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoadingDistricts = false;
        locationError = 'Unable to load districts. Please try again.';
      });
    }
  }

  // Load talukas when district changes
  Future<void> _loadTalukas(String district) async {
    setState(() {
      selectedDistrict = district;
      selectedTaluka = null;
      selectedVillageId = null;

      districtController.text = district;
      villageController.clear();

      talukas = [];
      villages = [];

      isLoadingTalukas = true;
      isLoadingVillages = false;
      locationError = null;
    });

    try {
      final result = await locationService.getTalukas(district);

      if (!mounted) return;

      setState(() {
        talukas = result;
        isLoadingTalukas = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoadingTalukas = false;
        locationError = 'Unable to load talukas. Please try again.';
      });
    }
  }

  // Load villages when taluka changes
  Future<void> _loadVillages(String taluka) async {
    final district = selectedDistrict;
    if (district == null) return;

    setState(() {
      selectedTaluka = taluka;
      selectedVillageId = null;
      villageController.clear();

      villages = [];
      isLoadingVillages = true;
      locationError = null;
    });

    try {
      final result = await locationService.getVillages(
        district: district,
        taluka: taluka,
      );

      if (!mounted) return;

      setState(() {
        villages = result;
        isLoadingVillages = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoadingVillages = false;
        locationError = 'Unable to load villages. Please try again.';
      });
    }
  }

  // Build registration payload for FastAPI
  Map<String, dynamic> getRegisterPayload() {
    return {
      'full_name': nameController.text.trim(),
      'email': emailController.text.trim().toLowerCase(),
      'phone_number': mobileController.text.trim(),
      'password': passwordController.text,
      'village': {
        'name': villageController.text.trim(),
        'district': districtController.text.trim(),
        if (selectedTaluka != null && selectedTaluka!.isNotEmpty)
          'taluka': selectedTaluka!.trim(),
        'state': 'Maharashtra',
      },
    };
  }

  Map<String, dynamic> getOfficerRegisterPayload() {
    final villageId = selectedVillageId;
    if (villageId == null || villageId <= 0) {
      throw const AuthApiException('Please select a village.');
    }

    return {
      'full_name': nameController.text.trim(),
      'email': emailController.text.trim().toLowerCase(),
      'phone_number': mobileController.text.trim(),
      'password': passwordController.text,
      'village_id': villageId,
    };
  }

  // Register citizen through backend
  Future<void> registerUser() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isLoading = true);

    try {
      // If officer portal mode, submit officer registration requiring admin approval
      if (widget.portalMode == 'officer') {
        final response = await authApiService.registerOfficer(
          getOfficerRegisterPayload(),
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              response['message']?.toString() ??
                  'अधिकारी नोंदणी यशस्वी! प्रशासकाच्या मंजुरीनंतर लॉगिन करता येईल.',
            ),
            backgroundColor: green,
          ),
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => LoginScreen(portalMode: widget.portalMode),
          ),
        );
        return;
      }

      // Send registration details to FastAPI
      final response = await authApiService.registerCitizen(
        getRegisterPayload(),
      );

      final user = response['user'];

      if (user is! Map<String, dynamic>) {
        throw const AuthApiException(
          'Invalid user information received from server.',
        );
      }

      final prefs = await SharedPreferences.getInstance();

      // Save non-sensitive profile information after successful registration
      await prefs.setString(
        'user_name',
        user['full_name']?.toString() ?? nameController.text.trim(),
      );

      await prefs.setString(
        'user_email',
        user['email']?.toString() ?? emailController.text.trim().toLowerCase(),
      );

      await prefs.setString(
        'user_mobile',
        user['phone_number']?.toString() ?? mobileController.text.trim(),
      );

      await prefs.setString(
        'user_village',
        villageController.text.trim(),
      );

      await prefs.setString(
        'user_district',
        districtController.text.trim(),
      );

      await prefs.setString(
        'user_role',
        user['role']?.toString() ?? 'villager',
      );

      await prefs.setBool('is_registered', true);
      await prefs.setBool('is_logged_in', false);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Registration successful! Please login.'),
          backgroundColor: green,
        ),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const LoginScreen(),
        ),
      );
    } on AuthApiException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Registration failed. Please try again.'),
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
          // Village background
          Image.asset(
            'assets/images/login_background.png',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return const ColoredBox(
                color: Color(0xFFE8F2E8),
              );
            },
          ),

          // Light overlay
          Container(
            color: Colors.white.withAlpha(65),
          ),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 420,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(242),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(25),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Registration icon
                          Center(
                            child: Container(
                              height: 76,
                              width: 76,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE5F3E9),
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: const Icon(
                                Icons.person_add_alt_1_rounded,
                                color: green,
                                size: 42,
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          Text(
                            AppLanguage.instance
                                .translate('नवीन खाते तयार करा'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.bold,
                              color: darkGreen,
                            ),
                          ),

                          const SizedBox(height: 8),

                          Text(
                            AppLanguage.instance
                                .translate('ग्रामसक्षममध्ये आपले स्वागत आहे'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.black54,
                            ),
                          ),

                          const SizedBox(height: 24),

                          // 1. Full name
                          _buildLabel('पूर्ण नाव'),
                          _buildField(
                            controller: nameController,
                            hint: 'तुमचे पूर्ण नाव टाका',
                            icon: Icons.person_outline,
                            validator: (value) {
                              if (value == null || value.trim().length < 2) {
                                return AppLanguage.instance.translate(
                                  'कृपया तुमचे नाव टाका',
                                );
                              }
                              return null;
                            },
                          ),

                          // 2. Email
                          _buildLabel('ईमेल पत्ता'),
                          _buildField(
                            controller: emailController,
                            hint:
                                'तुमचा ईमेल पत्ता टाका (उदा. user@example.com)',
                            icon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return AppLanguage.instance.translate(
                                  'कृपया ईमेल पत्ता टाका',
                                );
                              }

                              final emailRegex = RegExp(
                                r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
                              );

                              if (!emailRegex.hasMatch(value.trim())) {
                                return AppLanguage.instance.translate(
                                  'योग्य ईमेल पत्ता टाका',
                                );
                              }

                              return null;
                            },
                          ),

                          // 3. Mobile number
                          _buildLabel('मोबाईल नंबर'),
                          _buildField(
                            controller: mobileController,
                            hint: '10 अंकी मोबाईल नंबर',
                            icon: Icons.phone_android,
                            keyboardType: TextInputType.phone,
                            maxLength: 10,
                            validator: (value) {
                              if (value == null ||
                                  !RegExp(r'^[6-9][0-9]{9}$')
                                      .hasMatch(value.trim())) {
                                return AppLanguage.instance.translate(
                                  'योग्य 10 अंकी मोबाईल नंबर टाका',
                                );
                              }
                              return null;
                            },
                          ),

                          // 4. District dropdown
                          _buildLabel('जिल्ह्याचे नाव'),
                          _buildLocationDropdown<String>(
                            value: selectedDistrict,
                            hint: 'जिल्हा निवडा',
                            icon: Icons.map_outlined,
                            isLoading: isLoadingDistricts,
                            items: districts.map((district) {
                              return DropdownMenuItem<String>(
                                value: district,
                                child: Text(district),
                              );
                            }).toList(),
                            onChanged: (value) {
                              if (value != null) {
                                _loadTalukas(value);
                              }
                            },
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return AppLanguage.instance
                                    .translate('कृपया जिल्हा निवडा');
                              }
                              return null;
                            },
                          ),

                          // 5. Taluka dropdown
                          _buildLabel('तालुक्याचे नाव'),
                          _buildLocationDropdown<String>(
                            value: selectedTaluka,
                            hint: selectedDistrict == null
                                ? 'प्रथम जिल्हा निवडा'
                                : 'तालुका निवडा',
                            icon: Icons.location_city_outlined,
                            isLoading: isLoadingTalukas,
                            items: talukas.map((taluka) {
                              return DropdownMenuItem<String>(
                                value: taluka,
                                child: Text(taluka),
                              );
                            }).toList(),
                            onChanged: selectedDistrict == null
                                ? null
                                : (value) {
                                    if (value != null) {
                                      _loadVillages(value);
                                    }
                                  },
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return AppLanguage.instance
                                    .translate('कृपया तालुका निवडा');
                              }
                              return null;
                            },
                          ),

                          // 6. Village dropdown
                          _buildLabel('गावाचे नाव'),
                          _buildLocationDropdown<int>(
                            value: selectedVillageId,
                            hint: selectedTaluka == null
                                ? 'प्रथम तालुका निवडा'
                                : 'गाव निवडा',
                            icon: Icons.location_on_outlined,
                            isLoading: isLoadingVillages,
                            items: villages
                                .map((village) {
                                  final id = int.tryParse(
                                    village['id']?.toString() ?? '',
                                  );
                                  final name =
                                      village['name']?.toString() ?? '';

                                  if (id == null) return null;
                                  return DropdownMenuItem<int>(
                                    value: id,
                                    child: Text(name),
                                  );
                                })
                                .whereType<DropdownMenuItem<int>>()
                                .toList(),
                            onChanged: selectedTaluka == null
                                ? null
                                : (villageId) {
                                    if (villageId != null) {
                                      final villageRecord = villages.firstWhere(
                                        (village) =>
                                            int.tryParse(
                                              village['id']?.toString() ?? '',
                                            ) ==
                                            villageId,
                                      );
                                      setState(() {
                                        selectedVillageId = villageId;
                                        villageController.text =
                                            villageRecord['name']?.toString() ??
                                                '';
                                      });
                                    }
                                  },
                            validator: (value) {
                              if (value == null || value <= 0) {
                                return AppLanguage.instance
                                    .translate('कृपया गाव निवडा');
                              }
                              return null;
                            },
                          ),

                          if (locationError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              locationError!,
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 12,
                              ),
                            ),
                            TextButton(
                              onPressed: (isLoadingDistricts ||
                                      isLoadingTalukas ||
                                      isLoadingVillages)
                                  ? null
                                  : selectedTaluka != null
                                      ? () => _loadVillages(selectedTaluka!)
                                      : selectedDistrict != null
                                          ? () =>
                                              _loadTalukas(selectedDistrict!)
                                          : _loadDistricts,
                              child: const Text('पुन्हा प्रयत्न करा'),
                            ),
                          ],

                          // 7. Password
                          _buildLabel('पासवर्ड तयार करा'),
                          _buildField(
                            controller: passwordController,
                            hint: 'किमान 8 अक्षरे',
                            icon: Icons.lock_outline,
                            obscureText: hidePassword,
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
                            validator: (value) {
                              if (value == null || value.length < 8) {
                                return AppLanguage.instance.translate(
                                  'पासवर्ड किमान 8 अक्षरांचा असावा',
                                );
                              }
                              return null;
                            },
                          ),

                          // 8. Confirm password
                          _buildLabel('पासवर्ड पुन्हा टाका'),
                          _buildField(
                            controller: confirmPasswordController,
                            hint: 'पासवर्ड पुन्हा टाका',
                            icon: Icons.verified_user_outlined,
                            obscureText: hideConfirmPassword,
                            suffixIcon: IconButton(
                              onPressed: () {
                                setState(() {
                                  hideConfirmPassword = !hideConfirmPassword;
                                });
                              },
                              icon: Icon(
                                hideConfirmPassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return AppLanguage.instance.translate(
                                  'पासवर्ड पुन्हा टाका',
                                );
                              }

                              if (value != passwordController.text) {
                                return AppLanguage.instance.translate(
                                  'दोन्ही पासवर्ड जुळत नाहीत',
                                );
                              }

                              return null;
                            },
                          ),

                          const SizedBox(height: 26),

                          // Register button
                          SizedBox(
                            height: 52,
                            child: ElevatedButton(
                              onPressed: isLoading ? null : registerUser,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: green,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(13),
                                ),
                              ),
                              child: isLoading
                                  ? const SizedBox(
                                      height: 23,
                                      width: 23,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2.5,
                                      ),
                                    )
                                  : const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          'Register करा',
                                          style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Icon(Icons.arrow_forward),
                                      ],
                                    ),
                            ),
                          ),

                          const SizedBox(height: 14),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Flexible(
                                child: Text(
                                  'आधीच खाते आहे?',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  Navigator.pushReplacement(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => const LoginScreen(),
                                    ),
                                  );
                                },
                                child: const Text(
                                  'Login',
                                  style: TextStyle(
                                    color: green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 4),

                          const Text(
                            'ग्रामसक्षम • स्मार्ट व्हिलेज सेवा',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.black45,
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
        ],
      ),
    );
  }

  // Styled location dropdown matching existing text fields
  Widget _buildLocationDropdown<T>({
    required T? value,
    required String hint,
    required IconData icon,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?>? onChanged,
    required String? Function(T?) validator,
    bool isLoading = false,
  }) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        hintText: AppLanguage.instance.translate(hint),
        prefixIcon: Icon(
          icon,
          color: const Color(0xFF39805A),
        ),
        suffixIcon: isLoading
            ? const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: green,
                  ),
                ),
              )
            : null,
        filled: true,
        fillColor: const Color(0xFFF2F7F2),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Color(0xFFDCE7DE),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Color(0xFFDCE7DE),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Color(0xFF39805A),
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Colors.redAccent,
          ),
        ),
      ),
      items: items,
      onChanged: isLoading ? null : onChanged,
      validator: validator,
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 8,
        top: 14,
      ),
      child: Text(
        AppLanguage.instance.translate(text),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF263B30),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    int? maxLength,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      maxLength: maxLength,
      validator: validator,
      decoration: InputDecoration(
        hintText: AppLanguage.instance.translate(hint),
        prefixIcon: Icon(
          icon,
          color: const Color(0xFF39805A),
        ),
        suffixIcon: suffixIcon,
        counterText: '',
        filled: true,
        fillColor: const Color(0xFFF2F7F2),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Color(0xFFDCE7DE),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Color(0xFFDCE7DE),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Color(0xFF39805A),
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Colors.redAccent,
          ),
        ),
      ),
    );
  }
}
