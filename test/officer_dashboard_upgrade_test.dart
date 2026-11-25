import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:gramsaksham_app/language/app_language.dart';
import 'package:gramsaksham_app/screens/officer/officer_feedback_screen.dart';
import 'package:gramsaksham_app/screens/officer/officer_citizens_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppLanguage.instance.load();
  });

  group('Officer Dashboard Upgrade Tests', () {
    test('AppLanguage contains translations for all new officer upgrade keys', () async {
      final appLang = AppLanguage.instance;

      final keysToVerify = [
        'नागरिक व लाभार्थी निर्देशिका',
        'नोंदणीकृत नागरिक व सेवा इतिहास',
        'नागरिक अभिप्राय व सहभाग कक्ष',
        'गावासाठी सूचना व सेवा अभिप्राय',
        'नागरिक निर्देशिका',
        'अभिप्राय कक्ष',
        'अभिप्राय कृती नोंदवा',
        'तपासले / विचाराधीन',
        'मंजूर केले',
        'अंमलात आणले',
        'पूर्ण / बंद',
        'एकूण नागरिक',
        'दाखल तक्रारी',
        'सेवा अर्ज',
        'सर्व नागरिक',
        'तक्रारदार नागरिक',
        'दाखले अर्जदार',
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

    testWidgets('OfficerFeedbackScreen and OfficerCitizensScreen instantiate cleanly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: OfficerFeedbackScreen(),
        ),
      );
      expect(find.byType(OfficerFeedbackScreen), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: OfficerCitizensScreen(),
        ),
      );
      expect(find.byType(OfficerCitizensScreen), findsOneWidget);
    });
  });
}
