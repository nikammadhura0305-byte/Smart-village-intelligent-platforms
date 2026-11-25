import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:gramsaksham_app/language/app_language.dart';
import 'package:gramsaksham_app/screens/officer/officer_village_assignment_screen.dart';
import 'package:gramsaksham_app/services/auth_api_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppLanguage.instance.load();
  });

  group('Officer Village Assignment & Routing Tests', () {
    testWidgets('OfficerVillageAssignmentScreen renders with title and assignment form', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: OfficerVillageAssignmentScreen(),
        ),
      );
      await tester.pump();

      // Verify app bar title
      expect(find.byType(AppBar), findsOneWidget);
      expect(find.textContaining('गाव पदनिर्देशन'), findsWidgets);

      // Verify icon and cards
      expect(find.byIcon(Icons.location_city_rounded), findsOneWidget);
      expect(find.textContaining('जिल्हा निवडा'), findsWidgets);
    });

    test('AuthApiService correctly saves and restores user_village_id in profile', () async {
      final auth = AuthApiService.instance;

      final testUser = {
        'id': 42,
        'full_name': 'Santosh Patil',
        'email': 'santosh@test.example',
        'role': 'village_officer',
        'village_id': 105,
        'village': {
          'id': 105,
          'name': 'Shivaji Nagar',
          'district': 'Pune',
          'taluka': 'Haveli',
        },
      };

      await auth.saveUserProfile(testUser);

      final cached = await auth.getCachedUserProfile();
      expect(cached, isNotNull);
      expect(cached!['village_id'], 105);
      expect(cached['village']['id'], 105);
      expect(cached['village']['name'], 'Shivaji Nagar');
      expect(cached['village']['district'], 'Pune');
      expect(cached['village']['taluka'], 'Haveli');

      // Logout cleans up village_id
      await auth.logout();
      final afterLogout = await auth.getCachedUserProfile();
      expect(afterLogout, isNull);
    });

    test('Multilingual text helper translates assignment keys in Marathi, Hindi, English', () {
      final lang = AppLanguage.instance;

      final mrText = lang.text(
        mr: 'अधिकारी गाव पदनिर्देशन',
        hi: 'अधिकारी गांव असाइनमेंट',
        en: 'Officer Village Assignment',
      );
      expect(mrText, isNotEmpty);
    });
  });
}
