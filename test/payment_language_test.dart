import 'package:fitvisions/services/app_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Payment and registration labels follow the active language', () {
    addTearDown(() => AppLanguage.locale.value = const Locale('en'));
    for (final label in [
      'This card has expired',
      'Choose expiry month and year',
      'Enter CVV',
      'MM/YY',
      'Basic Plan • 3 OMR',
      '7 OMR / 6 Months',
      'Expires on: 2026',
      'Edit and save results',
      'Registered successfully.'
    ]) {
      AppLanguage.locale.value = const Locale('ar');
      expect(tr(label), isNot(matches(RegExp('[A-Za-z]'))), reason: label);
      AppLanguage.locale.value = const Locale('en');
      expect(tr(label), label);
    }
  });
}
