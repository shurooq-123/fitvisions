import 'package:flutter/material.dart';
import 'package:fitvisions/services/appearance.dart';
import 'package:fitvisions/main.dart';
import 'package:fitvisions/services/app_language.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Welcome switches and saves language before authentication',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const FitVisionsApp());
    await tester.pumpAndSettle();
    expect(find.text('Login'), findsOneWidget);
    final dots = find.byIcon(Icons.more_vert);
    expect(tester.getCenter(dots).dx, lessThan(60));
    expect(find.text('العربية'), findsNothing);
    await tester.tap(dots);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.translate), findsOneWidget);
    await tester.tap(find.widgetWithIcon(ChoiceChip, Icons.dark_mode_outlined));
    await tester.pumpAndSettle();
    await Appearance.load();
    expect(Appearance.mode.value, ThemeMode.dark);
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(tester.getCenter(dots).dx, lessThan(60));
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(find.text('إنشاء حساب'), findsOneWidget);
    await AppLanguage.load();
    expect(AppLanguage.locale.value.languageCode, 'ar');
    await tester.tap(dots);
    await tester.pumpAndSettle();
    await tester
        .tap(find.widgetWithIcon(ChoiceChip, Icons.light_mode_outlined));
    await tester.pumpAndSettle();
    expect(Appearance.mode.value, ThemeMode.light);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Register'), findsOneWidget);
  });
}
