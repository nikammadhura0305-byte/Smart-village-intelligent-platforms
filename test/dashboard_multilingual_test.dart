import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gramsaksham_app/language/app_language.dart';
import 'package:gramsaksham_app/screens/home/citizen_home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  final devanagariRegex = RegExp(r'[\u0900-\u097F]');

  testWidgets('CitizenHomeScreen renders 100% English when English is selected', (WidgetTester tester) async {
    await AppLanguage.instance.setLanguage('English');

    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.instance.locale,
        home: const CitizenHomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final textFinders = find.byType(Text);
    final List<String> renderedEnglishTexts = [];
    final List<String> devanagariFailures = [];

    for (final element in textFinders.evaluate()) {
      final widget = element.widget as Text;
      final text = widget.data ?? widget.textSpan?.toPlainText() ?? '';
      if (text.trim().isNotEmpty) {
        renderedEnglishTexts.add(text.trim());
        if (devanagariRegex.hasMatch(text)) {
          devanagariFailures.add(text);
        }
      }
    }

    print('================ RENDERED ENGLISH STRINGS (${renderedEnglishTexts.length}) ================');
    for (final t in renderedEnglishTexts) {
      print('  • $t');
    }

    expect(
      devanagariFailures,
      isEmpty,
      reason: 'No Devanagari strings should appear in English mode. Found: $devanagariFailures',
    );
  });

  testWidgets('CitizenHomeScreen renders pure Marathi when Marathi is selected', (WidgetTester tester) async {
    await AppLanguage.instance.setLanguage('Marathi');

    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.instance.locale,
        home: const CitizenHomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final textFinders = find.byType(Text);
    final List<String> renderedMarathiTexts = [];

    for (final element in textFinders.evaluate()) {
      final widget = element.widget as Text;
      final text = widget.data ?? widget.textSpan?.toPlainText() ?? '';
      if (text.trim().isNotEmpty) {
        renderedMarathiTexts.add(text.trim());
      }
    }

    print('================ RENDERED MARATHI STRINGS (${renderedMarathiTexts.length}) ================');
    for (final t in renderedMarathiTexts) {
      print('  • $t');
    }

    // Verify key Marathi strings are present
    expect(renderedMarathiTexts.contains('ग्रामसक्षम'), isTrue);
    expect(renderedMarathiTexts.contains('एकूण तक्रारी'), isTrue);
    expect(renderedMarathiTexts.contains('प्रगतीपथावर'), isTrue);
    expect(renderedMarathiTexts.contains('निवारण झाले'), isTrue);
    expect(renderedMarathiTexts.contains('शासकीय सेवा व दाखले'), isTrue);
  });

  testWidgets('CitizenHomeScreen renders pure Hindi when Hindi is selected', (WidgetTester tester) async {
    await AppLanguage.instance.setLanguage('Hindi');

    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.instance.locale,
        home: const CitizenHomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final textFinders = find.byType(Text);
    final List<String> renderedHindiTexts = [];

    for (final element in textFinders.evaluate()) {
      final widget = element.widget as Text;
      final text = widget.data ?? widget.textSpan?.toPlainText() ?? '';
      if (text.trim().isNotEmpty) {
        renderedHindiTexts.add(text.trim());
      }
    }

    print('================ RENDERED HINDI STRINGS (${renderedHindiTexts.length}) ================');
    for (final t in renderedHindiTexts) {
      print('  • $t');
    }

    // Verify key Hindi strings are present
    expect(renderedHindiTexts.contains('कुल शिकायतें'), isTrue);
    expect(renderedHindiTexts.contains('प्रगति पर'), isTrue);
    expect(renderedHindiTexts.contains('सरकारी सेवाएँ और प्रमाण पत्र'), isTrue);
  });
}
