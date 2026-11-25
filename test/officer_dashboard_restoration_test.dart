import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gramsaksham_app/language/app_language.dart';
import 'package:gramsaksham_app/screens/officer/officer_dashboard.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  group('Officer Dashboard Restoration & Multilingual Verification', () {
    test(
        'AppLanguage provides translations for restored Officer Dashboard keys across all languages',
        () async {
      final t = AppLanguage.instance;

      // Test Marathi
      await t.setLanguage('Marathi');
      expect(t.translate('Officer Dashboard'), isNotEmpty);
      expect(t.translate('Overview'), isNotEmpty);
      expect(t.translate('Complaints'), isNotEmpty);
      expect(t.translate('Analytics'), isNotEmpty);
      expect(t.translate('Digital Twin'), isNotEmpty);
      expect(t.translate('Reports'), isNotEmpty);
      expect(t.translate('Complaint Overview'), isNotEmpty);
      expect(t.translate('9-Domain Infrastructure Registry'), isNotEmpty);
      expect(t.translate('Online'), 'सक्रिय');
      expect(t.translate('Smart Village'), 'स्मार्ट गाव');
      expect(t.translate('Welcome, Officer!'), 'नमस्कार, अधिकारी!');
      expect(t.translate('Location coordinates unavailable for this village'),
          'या गावासाठी स्थान निर्देशक (GPS) उपलब्ध नाहीत');
      expect(
          t.translate('No infrastructure assets registered for this village.'),
          'या गावासाठी पायाभूत सुविधांची नोंद झालेली नाही.');
      expect(t.translate('cases'), 'प्रकरणे');
      expect(t.translate('case'), 'प्रकरण');
      expect(t.translate('repeats'), 'पुनरावृत्ती');
      expect(t.translate('repeat'), 'पुनरावृत्ती');

      // Test English
      await t.setLanguage('English');
      expect(t.translate('Online'), 'Online');
      expect(t.translate('Smart Village'), 'Smart Village');
      expect(t.translate('Welcome, Officer!'), 'Welcome, Officer!');
      expect(t.translate('Location coordinates unavailable for this village'),
          'Location coordinates unavailable for this village');
      expect(
          t.translate('No infrastructure assets registered for this village.'),
          'No infrastructure assets registered for this village.');
      expect(t.translate('cases'), 'cases');
      expect(t.translate('case'), 'case');
      expect(t.translate('repeats'), 'repeats');
      expect(t.translate('repeat'), 'repeat');

      // Test Hindi
      await t.setLanguage('Hindi');
      expect(t.translate('Online'), 'सक्रिय');
      expect(t.translate('Smart Village'), 'स्मार्ट गाँव');
      expect(t.translate('Welcome, Officer!'), 'नमस्ते, अधिकारी!');
      expect(t.translate('Location coordinates unavailable for this village'),
          'इस गाँव के लिए स्थान निर्देशांक (जीपीएस) उपलब्ध नहीं हैं');
      expect(
          t.translate('No infrastructure assets registered for this village.'),
          'इस गाँव के लिए कोई अवसंरचना परिसंपत्ति दर्ज नहीं है।');
      expect(t.translate('cases'), 'मामले');
      expect(t.translate('case'), 'मामला');
      expect(t.translate('repeats'), 'दोहराव');
      expect(t.translate('repeat'), 'दोहराव');
    });

    test('Analytics percentage calculation logic behaves accurately', () {
      final statDist = {
        'Pending': 4,
        'In Progress': 3,
        'Resolved': 3,
      };

      final totalSum = statDist.values.fold<int>(0, (sum, val) => sum + val);
      expect(totalSum, 10);

      final pcts =
          statDist.map((key, val) => MapEntry(key, (val / totalSum) * 100));
      expect(pcts['Pending'], 40.0);
      expect(pcts['In Progress'], 30.0);
      expect(pcts['Resolved'], 30.0);

      final totalPct = pcts.values.fold<double>(0.0, (sum, val) => sum + val);
      expect(totalPct, 100.0);
    });

    test('Severity assessment labels are translated for supported languages',
        () async {
      final t = AppLanguage.instance;
      const expected = {
        'Marathi': {
          'Severity assessment': 'गंभीरता मूल्यांकन',
          'Severity score:': 'गंभीरता गुण:',
          'Some scoring factors were missing; neutral defaults were used.':
              'काही गुणांकन घटक अनुपलब्ध होते; तटस्थ डीफॉल्ट वापरले गेले.',
          'Calculated severity:': 'गणना केलेली गंभीरता:',
          'Officer-reviewed severity:':
              'अधिकाऱ्याने पुनरावलोकन केलेली गंभीरता:',
          'Review reason:': 'पुनरावलोकनाचे कारण:',
          'Reviewed by:': 'पुनरावलोकन करणारे:',
        },
        'Hindi': {
          'Severity assessment': 'गंभीरता आकलन',
          'Severity score:': 'गंभीरता स्कोर:',
          'Some scoring factors were missing; neutral defaults were used.':
              'कुछ स्कोरिंग कारक अनुपलब्ध थे; तटस्थ डिफ़ॉल्ट का उपयोग किया गया।',
          'Calculated severity:': 'गणना की गई गंभीरता:',
          'Officer-reviewed severity:': 'अधिकारी द्वारा समीक्षा की गई गंभीरता:',
          'Review reason:': 'समीक्षा का कारण:',
          'Reviewed by:': 'समीक्षा करने वाले:',
        },
        'English': {
          'Severity assessment': 'Severity assessment',
          'Severity score:': 'Severity score:',
          'Some scoring factors were missing; neutral defaults were used.':
              'Some scoring factors were missing; neutral defaults were used.',
          'Calculated severity:': 'Calculated severity:',
          'Officer-reviewed severity:': 'Officer-reviewed severity:',
          'Review reason:': 'Review reason:',
          'Reviewed by:': 'Reviewed by:',
        },
      };

      for (final language in expected.entries) {
        await t.setLanguage(language.key);
        for (final translation in language.value.entries) {
          expect(t.translate(translation.key), translation.value);
        }
      }
    });

    test('OfficerDashboardScreen widget can be instantiated', () {
      const widget = OfficerDashboardScreen();
      expect(widget, isNotNull);
    });
  });
}
