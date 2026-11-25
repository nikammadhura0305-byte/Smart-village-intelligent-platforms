import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../language/app_language.dart';
import '../../services/ai_api_service.dart';
import '../../services/complaint_api_service.dart';
import '../../services/complaint_storage.dart';
import 'complaint_success_screen.dart';

class AIProcessingScreen extends StatefulWidget {
  final String category;
  final String location;
  final String description;
  final XFile? attachment;
  final bool isVideo;
  final String? liveGpsCoordinates;

  const AIProcessingScreen({
    super.key,
    required this.category,
    required this.location,
    required this.description,
    this.attachment,
    this.isVideo = false,
    this.liveGpsCoordinates,
  });

  @override
  State<AIProcessingScreen> createState() => _AIProcessingScreenState();
}

class _AIProcessingScreenState extends State<AIProcessingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int _currentStep = 0;
  String? _errorMessage;

  final List<String> _steps = [
    'तक्रारीची माहिती तपासत आहोत...',
    'AI द्वारे समस्येचा प्रकार व तीव्रता ओळखत आहोत...',
    'योग्य ग्रामपंचायत विभाग निश्चित करत आहोत...',
    'तक्रार सुरक्षितपणे सर्व्हरवर नोंदवत आहोत...',
  ];

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    _executeAiAndSubmission();
  }

  Future<void> _executeAiAndSubmission() async {
    setState(() {
      _currentStep = 0;
      _errorMessage = null;
    });

    try {
      // Step 1: Prepare data & extract coordinates
      await Future.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      setState(() => _currentStep = 1);

      double? lat;
      double? lon;
      if (widget.liveGpsCoordinates != null &&
          widget.liveGpsCoordinates!.contains(',')) {
        final parts = widget.liveGpsCoordinates!.split(',');
        if (parts.length >= 2) {
          lat = double.tryParse(parts[0].trim());
          lon = double.tryParse(parts[1].trim());
        }
      }

      // Step 2: Call FastAPI AI prediction endpoint
      try {
        await AiApiService.instance.analyzeComplaint(
          complaintText: widget.description,
          language: AppLanguage.instance.language,
        );
      } catch (e) {
        debugPrint('AI analysis note (proceeding with rule engine): $e');
      }

      if (!mounted) return;
      setState(() => _currentStep = 2);
      await Future.delayed(const Duration(milliseconds: 600));

      // Step 3: Submit complaint to FastAPI /citizen
      if (!mounted) return;
      setState(() => _currentStep = 3);

      final submitResponse =
          await ComplaintApiService.instance.submitComplaint(
        complaintText: widget.description,
        language: AppLanguage.instance.language,
        exactLocation: widget.location,
        latitude: lat,
        longitude: lon,
      );

      final int complaintId = submitResponse['complaint_id'] as int;

      // Step 4: Upload evidence photograph / video if provided
      if (widget.attachment != null) {
        try {
          final bytes = await widget.attachment!.readAsBytes();
          final mediaType = widget.isVideo ? 'video/mp4' : 'image/jpeg';
          await ComplaintApiService.instance.uploadEvidence(
            complaintId: complaintId,
            filename: widget.attachment!.name,
            mediaType: mediaType,
            bytes: bytes,
          );
        } catch (e) {
          debugPrint('Evidence upload note: $e');
        }
      }

      // Save local cache for offline browsing
      try {
        await ComplaintStorage.saveComplaint(
          category: widget.category,
          location: widget.location,
          description: widget.description,
        );
      } catch (_) {}

      if (!mounted) return;
      _controller.stop();

      // Navigate to success screen with real backend complaint ID
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ComplaintSuccessScreen(
            complaintId: '#$complaintId',
            category: widget.category,
            location: widget.location,
            description: widget.description,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _controller.stop();
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF16845B);
    const dark = Color(0xFF173D30);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8F5),
      appBar: AppBar(
        backgroundColor: green,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          AppLanguage.instance.translate('AI तक्रार विश्लेषण'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                if (_errorMessage != null) ...[
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Colors.red,
                    size: 72,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    AppLanguage.instance.translate('तक्रार नोंदणी अयशस्वी'),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          AppLanguage.instance.translate('मागे जा'),
                        ),
                      ),
                      const SizedBox(width: 16),
                      ElevatedButton.icon(
                        onPressed: () {
                          _controller.repeat();
                          _executeAiAndSubmission();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(
                          AppLanguage.instance.translate('पुन्हा प्रयत्न करा'),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  RotationTransition(
                    turns: _controller,
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: green,
                          width: 4,
                        ),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.psychology_rounded,
                          size: 48,
                          color: green,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    AppLanguage.instance
                        .translate('AI प्रणाली तक्रारीचे विश्लेषण करत आहे'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: dark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppLanguage.instance.translate(
                      'स्वयंचलित वर्गीकरण, प्राधान्य आणि विभाग निश्चिती सुरू आहे...',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 30),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFE0EBE4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: List.generate(_steps.length, (index) {
                        final isDone = index < _currentStep;
                        final isCurrent = index == _currentStep;

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Icon(
                                isDone
                                    ? Icons.check_circle_rounded
                                    : (isCurrent
                                        ? Icons.hourglass_top_rounded
                                        : Icons.radio_button_unchecked),
                                color: isDone
                                    ? green
                                    : (isCurrent
                                        ? Colors.orange
                                        : Colors.grey.shade400),
                                size: 24,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  AppLanguage.instance.translate(_steps[index]),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: isCurrent
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: isDone || isCurrent
                                        ? Colors.black87
                                        : Colors.grey.shade500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
