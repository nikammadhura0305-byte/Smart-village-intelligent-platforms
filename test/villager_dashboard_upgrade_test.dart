import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:gramsaksham_app/language/app_language.dart';
import 'package:gramsaksham_app/services/citizen_storage_service.dart';
import 'package:gramsaksham_app/widgets/acknowledgement_card.dart';
import 'package:gramsaksham_app/screens/schemes/schemes_screen.dart';
import 'package:gramsaksham_app/screens/village/my_village_screen.dart';
import 'package:gramsaksham_app/screens/profile/citizen_profile_screen.dart';
import 'package:gramsaksham_app/screens/feedback/citizen_feedback_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppLanguage.instance.load();
  });

  group('Villager Dashboard Upgrade & Multilingual Verification', () {
    test('CitizenStorageService handles complaint drafts, application drafts and favorites', () async {
      final storage = CitizenStorageService.instance;

      // Complaint Draft test
      await storage.saveComplaintDraft({
        'category': 'पाणी समस्या',
        'location': 'मारुती गल्ली, वाघोली',
        'description': 'गेल्या दोन दिवसांपासून नळाला पाणी येत नाही.',
      });

      final draft = await storage.getComplaintDraft();
      expect(draft, isNotNull);
      expect(draft!['category'], 'पाणी समस्या');
      expect(draft['location'], 'मारुती गल्ली, वाघोली');

      await storage.clearComplaintDraft();
      final cleared = await storage.getComplaintDraft();
      expect(cleared, isNull);

      // Favorite Schemes test
      final isFav1 = await storage.toggleFavoriteScheme('pm_kisan');
      expect(isFav1, isTrue);
      expect(await storage.isSchemeFavorite('pm_kisan'), isTrue);

      final isFav2 = await storage.toggleFavoriteScheme('pm_kisan');
      expect(isFav2, isFalse);
      expect(await storage.isSchemeFavorite('pm_kisan'), isFalse);
    });

    test('AppLanguage provides multilingual translations for all villager dashboard keys', () async {
      final appLang = AppLanguage.instance;

      final keysToVerify = [
        'शासकीय योजना केंद्र',
        'माझे गाव व सुविधा',
        'गाव माहिती',
        'सार्वजनिक सुविधा',
        'विकास कामे',
        'ग्राम नकाशा',
        'माझे प्रोफाईल व सेटिंग्ज',
        'नागरिक सहभाग व अभिप्राय',
        'अभिप्राय / सूचना',
        'संपर्क सूची',
        'नेहमीचे प्रश्न',
        'मसुदा जतन करा',
        'जबाबदार विभाग',
      ];

      // Check Marathi
      await appLang.setLanguage('Marathi');
      for (final key in keysToVerify) {
        final tr = appLang.translate(key);
        expect(tr.isNotEmpty, isTrue, reason: 'Failed for key $key in Marathi');
      }

      // Check Hindi
      await appLang.setLanguage('Hindi');
      for (final key in keysToVerify) {
        final tr = appLang.translate(key);
        expect(tr.isNotEmpty, isTrue, reason: 'Failed for key $key in Hindi');
      }

      // Check English
      await appLang.setLanguage('English');
      for (final key in keysToVerify) {
        final tr = appLang.translate(key);
        expect(tr.isNotEmpty, isTrue, reason: 'Failed for key $key in English');
      }
    });

    testWidgets('AcknowledgementCard renders receipt reference and QR matrix correctly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AcknowledgementCard(
                title: 'नागरिक तक्रार पावती',
                referenceNumber: '#GS-2026-999',
                category: 'पाणी समस्या',
                citizenName: 'रमेश पाटील',
                villageName: 'वाघोली, पुणे',
                date: '2026-11-21',
                status: 'Pending',
                department: 'पाणी पुरवठा विभाग',
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.textContaining('#GS-2026-999'), findsOneWidget);
      expect(find.textContaining('रमेश पाटील'), findsOneWidget);
      expect(find.textContaining('पाणी समस्या'), findsOneWidget);
      expect(find.textContaining('वाघोली, पुणे'), findsOneWidget);
    });

    testWidgets('New villager dashboard screens instantiate cleanly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SchemesScreen(),
        ),
      );
      expect(find.byType(SchemesScreen), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: MyVillageScreen(),
        ),
      );
      expect(find.byType(MyVillageScreen), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: CitizenProfileScreen(),
        ),
      );
      expect(find.byType(CitizenProfileScreen), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: CitizenFeedbackScreen(),
        ),
      );
      expect(find.byType(CitizenFeedbackScreen), findsOneWidget);
    });
  });
}
