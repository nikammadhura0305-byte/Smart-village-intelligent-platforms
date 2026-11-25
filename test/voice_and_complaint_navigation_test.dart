import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gramsaksham_app/language/app_language.dart';
import 'package:gramsaksham_app/screens/complaints/complaint_success_screen.dart';
import 'package:gramsaksham_app/screens/complaints/voice_recording_screen.dart';
import 'package:gramsaksham_app/screens/home/citizen_home_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppLanguage.instance.load();
  });

  group('Microphone and Multilingual Voice Input Tests', () {
    test('speechLocaleForLanguage maps languages to correct speech locales', () {
      expect(speechLocaleForLanguage('Marathi'), 'mr_IN');
      expect(speechLocaleForLanguage('मराठी'), 'mr_IN');
      expect(speechLocaleForLanguage('mr'), 'mr_IN');

      expect(speechLocaleForLanguage('Hindi'), 'hi_IN');
      expect(speechLocaleForLanguage('हिंदी'), 'hi_IN');
      expect(speechLocaleForLanguage('hi'), 'hi_IN');

      expect(speechLocaleForLanguage('English'), 'en_IN');
      expect(speechLocaleForLanguage('en'), 'en_IN');
      expect(speechLocaleForLanguage('en-in'), 'en_IN');
    });

    test('localeCandidatesForLanguage returns fallback chain for all 3 languages', () {
      final mrCandidates = localeCandidatesForLanguage('Marathi');
      expect(mrCandidates.contains('mr_IN'), isTrue);
      expect(mrCandidates.contains('mr-IN'), isTrue);

      final hiCandidates = localeCandidatesForLanguage('Hindi');
      expect(hiCandidates.contains('hi_IN'), isTrue);
      expect(hiCandidates.contains('hi-IN'), isTrue);

      final enCandidates = localeCandidatesForLanguage('English');
      expect(enCandidates.contains('en_IN'), isTrue);
      expect(enCandidates.contains('en-IN'), isTrue);
    });

    test('AppLanguage switches language and locale updates speech mapping dynamically', () async {
      await AppLanguage.instance.setLanguage('Marathi');
      expect(speechLocaleForLanguage(AppLanguage.instance.language), 'mr_IN');

      await AppLanguage.instance.setLanguage('Hindi');
      expect(speechLocaleForLanguage(AppLanguage.instance.language), 'hi_IN');

      await AppLanguage.instance.setLanguage('English');
      expect(speechLocaleForLanguage(AppLanguage.instance.language), 'en_IN');

      // Reset to Marathi default
      await AppLanguage.instance.setLanguage('Marathi');
    });
  });

  group('Complaint Submission Success Navigation Tests', () {
    testWidgets('Tapping Go to Home Page navigates to CitizenHomeScreen and replaces stack',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      await tester.pumpWidget(
        MaterialApp(
          home: const ComplaintSuccessScreen(
            complaintId: 'CMP-2026-TEST',
            category: 'पाणी समस्या',
            location: 'ग्रामपंचायत चौक',
            description: 'गेल्या ३ दिवसांपासून पाणीपुरवठा बंद आहे.',
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify success screen contents
      expect(find.text('CMP-2026-TEST'), findsOneWidget);
      expect(find.byIcon(Icons.home_rounded), findsOneWidget);

      // Tap 'मुख्य स्क्रीनवर जा' button
      final homeButton = find.widgetWithIcon(ElevatedButton, Icons.home_rounded);
      expect(homeButton, findsOneWidget);

      await tester.tap(homeButton);
      await tester.pumpAndSettle();

      // Verify CitizenHomeScreen is now displayed on the screen
      expect(find.byType(CitizenHomeScreen), findsOneWidget);
      // Verify ComplaintSuccessScreen was removed from the tree
      expect(find.byType(ComplaintSuccessScreen), findsNothing);
    });
  });
}
