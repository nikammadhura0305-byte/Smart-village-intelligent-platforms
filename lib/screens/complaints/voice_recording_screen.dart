import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../app_ui.dart';
import '../../language/app_language.dart';

String speechLocaleForLanguage(String language) {
  final l = language.trim().toLowerCase();
  if (l == 'hindi' || l == 'हिंदी' || l.startsWith('hi')) {
    return 'hi_IN';
  }
  if (l == 'english' || l.startsWith('en')) {
    return 'en_IN';
  }
  return 'mr_IN';
}

List<String> localeCandidatesForLanguage(String language) {
  final l = language.trim().toLowerCase();
  if (l == 'hindi' || l == 'हिंदी' || l.startsWith('hi')) {
    return ['hi_IN', 'hi-IN', 'hi'];
  }
  if (l == 'english' || l.startsWith('en')) {
    return ['en_IN', 'en-IN', 'en_US', 'en-US', 'en'];
  }
  return ['mr_IN', 'mr-IN', 'mr'];
}

class VoiceRecordingScreen extends StatefulWidget {
  final String language;
  final ValueChanged<String> onVoiceResult;

  const VoiceRecordingScreen({
    super.key,
    required this.language,
    required this.onVoiceResult,
  });

  @override
  State<VoiceRecordingScreen> createState() => _VoiceRecordingScreenState();
}

class _VoiceRecordingScreenState extends State<VoiceRecordingScreen>
    with SingleTickerProviderStateMixin {
  static const green = Color(0xFF078746);
  static const darkGreen = Color(0xFF174D35);

  final stt.SpeechToText speech = stt.SpeechToText();
  final TextEditingController recognizedController = TextEditingController();

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  bool available = false;
  bool isListening = false;
  bool isStarting = false;
  bool isPreparing = true;
  bool initialized = false;
  bool showLocaleChoices = false;

  String recognizedText = '';
  String statusKey = 'instructions';
  String? selectedLocaleId;
  String? selectedAlternativeLocaleId;
  List<stt.LocaleName> availableLocales = const [];
  Completer<bool>? _listeningStarted;

  String _text({
    required String mr,
    required String hi,
    required String en,
  }) {
    return AppLanguage.instance.text(mr: mr, hi: hi, en: en);
  }

  String get _localizedLanguageName => switch (AppLanguage.instance.language) {
        'Hindi' => _text(mr: 'हिंदी', hi: 'हिंदी', en: 'Hindi'),
        'English' => _text(mr: 'इंग्रजी', hi: 'अंग्रेज़ी', en: 'English'),
        _ => _text(mr: 'मराठी', hi: 'मराठी', en: 'Marathi'),
      };

  String get _currentLocaleTag =>
      selectedLocaleId ?? speechLocaleForLanguage(AppLanguage.instance.language);

  String get statusText => switch (statusKey) {
        'initializing' => _text(
            mr: 'माइक सुरू होत आहे...',
            hi: 'माइक शुरू हो रहा है...',
            en: 'Starting microphone...',
          ),
        'listening' => _text(
            mr: 'माइक सुरू आहे. आता स्पष्ट आवाजात बोला...',
            hi: 'माइक सक्रिय है। अब अपनी समस्या बोलें...',
            en: 'Listening now. Speak your problem clearly...',
          ),
        'capturing' => _text(
            mr: 'मजकूर नोंदवला जात आहे. बोलणे पूर्ण झाल्यावर तपासा.',
            hi: 'पाठ रिकॉर्ड हो रहा है। बोलना पूरा होने पर जाँचें।',
            en: 'Capturing speech. Review your text when finished.',
          ),
        'captured' => _text(
            mr: 'मजकूर मिळाला. आवश्यक असल्यास खाली बदल करा आणि सबमिट करा.',
            hi: 'पाठ मिल गया। यदि आवश्यक हो तो नीचे संपादित करें और सबमिट करें।',
            en: 'Text captured. You can edit it below before using.',
          ),
        'noSpeech' => _text(
            mr: 'कोणताही आवाज ओळखता आला नाही. पुन्हा माइक बटण दाबून बोला.',
            hi: 'कोई आवाज़ पहचानी नहीं गई। पुनः माइक दबाकर बोलें।',
            en: 'No speech detected. Tap the mic and try again.',
          ),
        'permissionDenied' => _text(
            mr: 'माइकची परवानगी नाकारली आहे. कृपया उपकरण सेटिंग्जमध्ये मायक्रोफोन परवानगी द्या.',
            hi: 'माइक की अनुमति अस्वीकार की गई। कृपया डिवाइस सेटिंग्स में अनुमति दें।',
            en: 'Microphone permission denied. Please enable microphone permission in device settings.',
          ),
        'networkError' => _text(
            mr: 'भाषण ओळख सेवेसाठी इंटरनेट जोडणी उपलब्ध नाही. इंटरनेट तपासून पुन्हा प्रयत्न करा.',
            hi: 'वाणी पहचान सेवा के लिए इंटरनेट कनेक्शन आवश्यक है। इंटरनेट जाँचें।',
            en: 'Internet connection error for speech service. Check connection and retry.',
          ),
        'localeError' => _text(
            mr: 'निवडलेल्या भाषेत भाषण ओळख सेवा सध्या उपलब्ध नाही.',
            hi: 'इस भाषा में वाणी पहचान सेवा उपलब्ध नहीं है।',
            en: 'Speech recognition in selected language is not currently available.',
          ),
        'chooseLocale' => _text(
            mr: 'निवडलेल्या भाषेत थेट ओळख झाली नाही. खालील पर्यायी भाषा तपासा.',
            hi: 'चुनी गई भाषा में पहचान नहीं हुई। नीचे भाषा जाँचें।',
            en: 'Could not auto-detect language. Please check available languages below.',
          ),
        'noMicrophone' => _text(
            mr: 'उपकरणाचा मायक्रोफोन आढळला नाही. माइक तपासा.',
            hi: 'डिवाइस का माइक नहीं मिला। कृपया माइक जाँचें।',
            en: 'No microphone found. Please check your device audio.',
          ),
        'unavailable' => _text(
            mr: 'या उपकरणावर भाषण ओळख सेवा उपलब्ध नाही. आपण खाली मजकूर टाईप करू शकता.',
            hi: 'इस डिवाइस पर भाषण पहचान सेवा उपलब्ध नहीं है। आप नीचे टाइप कर सकते हैं।',
            en: 'Speech recognition service is not available on this device. You can type below.',
          ),
        'startFailed' => _text(
            mr: 'माइक सुरू होऊ शकला नाही. पुन्हा प्रयत्न करा किंवा खाली टाईप करा.',
            hi: 'माइक शुरू नहीं हो सका। पुनः प्रयास करें या नीचे टाइप करें।',
            en: 'Could not start listening. Tap to try again or type below.',
          ),
        _ => _text(
            mr: 'माइक बटण दाबा आणि तुमची समस्या बोला.',
            hi: 'माइक बटन दबाएँ और अपनी समस्या बताएँ।',
            en: 'Tap the microphone button and speak your complaint.',
          ),
      };

  @override
  void initState() {
    super.initState();
    AppLanguage.instance.addListener(_languageChanged);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    unawaited(_initializeSpeech());
  }

  void _languageChanged() {
    if (mounted) {
      setState(() {
        selectedLocaleId = null;
      });
    }
  }

  Future<bool> _initializeSpeech() async {
    try {
      final result = await speech.initialize(
        onError: (error) {
          debugPrint('Speech error: ${error.errorMsg}');
          if (!(_listeningStarted?.isCompleted ?? true)) {
            _listeningStarted!.complete(false);
          }
          if (!mounted) return;

          setState(() {
            isListening = false;
            isStarting = false;
            statusKey = _errorStatusKey(error.errorMsg);
          });
        },
        onStatus: (status) {
          debugPrint('Speech status: $status');
          if (!mounted) return;

          setState(() {
            if (status == 'listening') {
              isListening = true;
              isStarting = false;
              statusKey = 'listening';
              if (!(_listeningStarted?.isCompleted ?? true)) {
                _listeningStarted!.complete(true);
              }
            } else if (status == 'done' || status == 'notListening') {
              isListening = false;
              isStarting = false;
              if (status == 'done' &&
                  (statusKey == 'listening' ||
                      statusKey == 'capturing' ||
                      statusKey == 'initializing')) {
                statusKey = recognizedController.text.trim().isEmpty
                    ? 'noSpeech'
                    : 'captured';
              }
            }
          });
        },
      );

      if (!mounted) return false;

      setState(() {
        initialized = true;
        available = result;
        isPreparing = false;
        if (!result) {
          statusKey = speech.hasError && speech.lastError != null
              ? _errorStatusKey(speech.lastError!.errorMsg)
              : 'unavailable';
        }
      });

      if (result) {
        try {
          availableLocales = await speech.locales();
        } catch (error) {
          debugPrint('Could not read available speech locales: $error');
        }
      }
      return result;
    } catch (e) {
      debugPrint('Initialization error: $e');
      if (!mounted) return false;

      setState(() {
        isPreparing = false;
        available = false;
        initialized = false;
        statusKey = 'unavailable';
      });
      return false;
    }
  }

  Future<String> findLocale(String language) async {
    final candidates = localeCandidatesForLanguage(language);

    if (kIsWeb) {
      return candidates.first.replaceAll('_', '-');
    }

    try {
      if (availableLocales.isEmpty) {
        try {
          availableLocales = await speech.locales();
        } catch (_) {}
      }

      // 1. Try matching against candidates in availableLocales
      for (final candidate in candidates) {
        final candNorm = candidate.replaceAll('_', '-').toLowerCase();
        for (final loc in availableLocales) {
          final locNorm = loc.localeId.replaceAll('_', '-').toLowerCase();
          if (locNorm == candNorm ||
              loc.localeId.toLowerCase() == candidate.toLowerCase()) {
            return loc.localeId;
          }
        }
      }

      // 2. Try prefix match
      final prefix = candidates.first.split('_')[0].toLowerCase();
      for (final loc in availableLocales) {
        final locId = loc.localeId.toLowerCase();
        if (locId.startsWith(prefix)) {
          return loc.localeId;
        }
      }

      // 3. Fallback to candidate default
      return candidates.first;
    } catch (e) {
      debugPrint('findLocale error: $e');
      return candidates.first;
    }
  }

  String _errorStatusKey(String message) {
    final normalized = message.toLowerCase();
    if (normalized.contains('not-allowed') ||
        normalized.contains('service-not-allowed') ||
        normalized.contains('permission')) {
      return 'permissionDenied';
    }
    if (normalized.contains('network')) return 'networkError';
    if (normalized.contains('no-speech') || normalized.contains('nospeech')) {
      return 'noSpeech';
    }
    if (normalized.contains('audio-capture')) return 'noMicrophone';
    if (normalized.contains('not supported') ||
        normalized.contains('speech_not_supported') ||
        normalized.contains('not available')) {
      return 'unavailable';
    }
    return 'startFailed';
  }

  Future<void> toggleListening() async {
    if (isStarting) return;

    if (speech.isListening) {
      await speech.stop();
      if (!mounted) return;

      setState(() {
        isListening = false;
        statusKey =
            recognizedController.text.trim().isEmpty ? 'noSpeech' : 'captured';
      });
      return;
    }

    setState(() {
      isStarting = true;
      statusKey = 'initializing';
    });

    try {
      bool ok = available;
      if (!ok) {
        ok = await _initializeSpeech();
      }

      if (!mounted) return;

      if (!ok) {
        setState(() {
          isStarting = false;
          isListening = false;
          statusKey = speech.hasError && speech.lastError != null
              ? _errorStatusKey(speech.lastError!.errorMsg)
              : 'unavailable';
        });
        return;
      }

      final localeToUse = selectedAlternativeLocaleId ??
          await findLocale(AppLanguage.instance.language);
      selectedLocaleId = localeToUse;

      _listeningStarted = Completer<bool>();
      setState(() {
        statusKey = 'listening';
      });

      await speech.listen(
        onResult: (result) {
          if (!mounted) return;

          setState(() {
            recognizedText = result.recognizedWords;
            recognizedController.value = TextEditingValue(
              text: recognizedText,
              selection: TextSelection.collapsed(offset: recognizedText.length),
            );
            if (recognizedText.trim().isNotEmpty) {
              statusKey = 'capturing';
            }
          });
        },
        listenOptions: stt.SpeechListenOptions(
          localeId: localeToUse,
          listenMode: stt.ListenMode.dictation,
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 4),
          cancelOnError: false,
          partialResults: true,
        ),
      );

      final started = await _listeningStarted!.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () => speech.isListening,
      );

      if (!mounted) return;
      setState(() {
        isStarting = false;
        if (started || speech.isListening) {
          isListening = true;
          statusKey = recognizedText.isEmpty ? 'listening' : 'capturing';
        } else {
          isListening = false;
          statusKey = speech.lastError == null
              ? 'startFailed'
              : _errorStatusKey(speech.lastError!.errorMsg);
        }
      });
    } catch (e) {
      debugPrint('toggleListening error: $e');
      if (!mounted) return;

      setState(() {
        isStarting = false;
        isListening = false;
        statusKey = speech.lastError == null
            ? 'startFailed'
            : _errorStatusKey(speech.lastError!.errorMsg);
      });
    }
  }

  Future<void> finishRecording() async {
    if (speech.isListening) {
      await speech.stop();
    }

    if (!mounted) return;

    final text = recognizedController.text.trim();

    if (text.isEmpty) {
      setState(() {
        statusKey = 'noSpeech';
      });
      return;
    }

    widget.onVoiceResult(text);
    Navigator.pop(context, text);
  }

  void _changeLanguage(String lang) {
    if (speech.isListening) {
      speech.stop();
    }
    AppLanguage.instance.setLanguage(lang);
    setState(() {
      selectedAlternativeLocaleId = null;
      selectedLocaleId = null;
      isListening = false;
    });
  }

  Widget _languageChip(String label, String langValue) {
    final active = AppLanguage.instance.language == langValue;
    return InkWell(
      onTap: () => _changeLanguage(langValue),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? green : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: active ? Colors.white : Colors.black87,
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    AppLanguage.instance.removeListener(_languageChanged);
    recognizedController.dispose();
    speech.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8F5),
      appBar: AppBar(
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        leadingWidth: 54,
        automaticallyImplyLeading: false,
        leading: IconButton(
          onPressed: () async {
            if (speech.isListening) {
              await speech.stop();
            }
            if (!context.mounted) return;
            Navigator.pop(context);
          },
          icon: const Icon(Icons.arrow_back_rounded, size: 28),
        ),
        title: Text(
          _text(
            mr: 'आवाजातून तक्रार नोंदवा',
            hi: 'आवाज़ से शिकायत दर्ज करें',
            en: 'Voice Complaint Recording',
          ),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    const SizedBox(height: 16),

                    // Language Quick Switcher
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xFFD6E3D8)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _languageChip('मराठी', 'Marathi'),
                          const SizedBox(width: 4),
                          _languageChip('हिंदी', 'Hindi'),
                          const SizedBox(width: 4),
                          _languageChip('English', 'English'),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    Text(
                      _text(
                        mr: 'तुमची समस्या बोला',
                        hi: 'अपनी समस्या बोलें',
                        en: 'Speak about your problem',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: darkGreen,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_text(
                        mr: 'निवडलेली भाषा',
                        hi: 'चुनी गई भाषा',
                        en: 'Selected Language',
                      )}: $_localizedLanguageName ($_currentLocaleTag)',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.black54,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Responsive Pulse Mic Button
                    Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (isListening)
                            ScaleTransition(
                              scale: _pulseAnimation,
                              child: Container(
                                width: 170,
                                height: 170,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.red.withValues(alpha: 0.2),
                                ),
                              ),
                            ),
                          GestureDetector(
                            onTap: isStarting ? null : toggleListening,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              width: 140,
                              height: 140,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isListening
                                    ? const Color(0xFFD32F2F)
                                    : green,
                                boxShadow: [
                                  BoxShadow(
                                    color: (isListening
                                            ? Colors.red
                                            : green)
                                        .withValues(alpha: 0.35),
                                    blurRadius: 18,
                                    spreadRadius: 2,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: isStarting
                                  ? const Center(
                                      child: SizedBox(
                                        width: 44,
                                        height: 44,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 3.5,
                                          color: Colors.white,
                                        ),
                                      ),
                                    )
                                  : Icon(
                                      isListening
                                          ? Icons.stop_rounded
                                          : Icons.mic_rounded,
                                      size: 72,
                                      color: Colors.white,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Status Text Badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isListening
                            ? Colors.red.withValues(alpha: 0.08)
                            : green.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isListening
                              ? Colors.red.withValues(alpha: 0.25)
                              : green.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isListening) ...[
                            Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              statusText,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isListening
                                    ? const Color(0xFFC62828)
                                    : darkGreen,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Recognized Text Field Header
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _text(
                          mr: 'नोंदवलेला मजकूर (संपादन करता येईल)',
                          hi: 'रिकॉर्ड किया गया पाठ (संपादित करें)',
                          en: 'Recognized Text (Editable)',
                        ),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: darkGreen,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Text Box
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFFD6E3D8),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.02),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: TextField(
                        controller: recognizedController,
                        onChanged: (value) => recognizedText = value,
                        minLines: 3,
                        maxLines: 6,
                        decoration: InputDecoration(
                          hintText: _text(
                            mr: 'उदा. आमच्या प्रभागात विजेचा खांब वाकला आहे. कृपया दुरुस्त करा.',
                            hi: 'उदा. हमारे वार्ड में बिजली का खंभा झुक गया है। कृपया मरम्मत करें।',
                            en: 'e.g. The streetlight pole in our ward is damaged. Please repair.',
                          ),
                          hintStyle: const TextStyle(
                            color: Colors.black38,
                            fontSize: 15,
                          ),
                          border: InputBorder.none,
                        ),
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.5,
                          color: Color(0xFF2B2D2B),
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Clear button if text exists
                    if (recognizedController.text.trim().isNotEmpty)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () {
                            setState(() {
                              recognizedText = '';
                              recognizedController.clear();
                              statusKey = 'instructions';
                            });
                          },
                          icon: const Icon(
                            Icons.clear_rounded,
                            size: 18,
                            color: Colors.black54,
                          ),
                          label: Text(
                            _text(
                              mr: 'मजकूर पुसा',
                              hi: 'साफ़ करें',
                              en: 'Clear text',
                            ),
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

            // Bottom Action Button
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: isStarting || isListening ? null : finishRecording,
                  icon: const Icon(Icons.check_circle_rounded, size: 22),
                  label: Text(
                    _text(
                      mr: 'हा मजकूर तक्रारीत वापरा',
                      hi: 'इस पाठ का उपयोग करें',
                      en: 'Use This Text in Complaint',
                    ),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
