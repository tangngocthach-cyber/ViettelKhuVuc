import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vinhhung_app/ui_language.dart';

void main() {
  testWidgets('Language choice survives reload', (tester) async {
    SharedPreferences.setMockInitialValues({});
    uiEnglish.value = false;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: UiLanguagePicker())));
    await tester.tap(find.byType(DropdownButton<bool>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();
    expect(uiEnglish.value, isTrue);
    uiEnglish.value = false;
    await restoreUiLanguage();
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget);
    uiEnglish.value = false;
  });
}
