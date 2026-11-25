import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gramsaksham_app/language/app_language.dart';
import 'package:gramsaksham_app/screens/verification/verification_screen.dart';
import 'package:gramsaksham_app/services/api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppLanguage.instance.load();
    await AppLanguage.instance.setLanguage('English');
  });

  group('API Config & Routes Verification', () {
    test('ApiConfig returns standard base URL and supports override', () {
      ApiConfig.setBaseUrl('http://192.168.1.100:8000/api/v1');
      expect(ApiConfig.baseUrl, 'http://192.168.1.100:8000/api/v1');

      // Clear custom override
      ApiConfig.setBaseUrl('');
      expect(ApiConfig.baseUrl.isNotEmpty, true);
    });
  });

  group('VerificationScreen UI and Interaction', () {
    testWidgets('renders complaint details and verification options', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));

      await tester.pumpWidget(
        const MaterialApp(
          home: VerificationScreen(
            complaintId: '42',
            category: 'Roads & Transport',
            location: 'Shivaji Chowk, Baramati',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Complaint Verification'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      expect(find.text('Roads & Transport'), findsOneWidget);
      expect(find.text('Shivaji Chowk, Baramati'), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('Rejected'), findsOneWidget);
      expect(find.text('Needs Rework'), findsOneWidget);
      expect(find.text('Submit Verification'), findsOneWidget);
    });

    testWidgets('warns if user submits without selecting verification result', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));

      await tester.pumpWidget(
        const MaterialApp(
          home: VerificationScreen(
            complaintId: '42',
            category: 'Water Supply',
            location: 'Main Tank, Pune',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final submitBtn = find.text('Submit Verification');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Please select a verification result.'), findsOneWidget);
    });

    testWidgets('selecting Verified updates selection state', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));

      await tester.pumpWidget(
        const MaterialApp(
          home: VerificationScreen(
            complaintId: '42',
            category: 'Electricity',
            location: 'Ward 2',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final verifiedOption = find.text('Verified');
      await tester.ensureVisible(verifiedOption);
      await tester.tap(verifiedOption);
      await tester.pumpAndSettle();

      expect(find.text('Work is completed satisfactorily'), findsOneWidget);
    });
  });
}
