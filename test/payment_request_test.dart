import 'package:fitvisions/screens/payment_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Expiry includes the day, including when the form stays open overnight',
      () {
    final today = DateTime(2026, 12, 18, 23, 59);
    expect(validExpiry(DateTime(2026, 12, 9), today), isFalse);
    expect(validExpiry(DateTime(2026, 12, 18), today), isTrue);
    expect(validExpiry(DateTime(2026, 12, 19), today), isTrue);
    expect(validExpiry(today, DateTime(2026, 12, 19)), isFalse);
  });
  testWidgets(
      'Payment without a subscription redirects to plan selection and offers editable demo fields',
      (tester) async {
    await tester.pumpWidget(MaterialApp(home: const PaymentScreen(), routes: {
      '/subscription': (_) => const Scaffold(body: Text('Plan selection')),
    }));
    expect(find.byType(TextFormField), findsNWidgets(4));
    expect(find.textContaining('No money will be charged'), findsOneWidget);
    await tester.ensureVisible(find.text('Choose subscription'));
    await tester.tap(find.text('Choose subscription'));
    await tester.pumpAndSettle();
    expect(find.text('Plan selection'), findsOneWidget);
  });
  testWidgets('Payment validates input and submits only subscription ID',
      (tester) async {
    String? saved;
    await tester.pumpWidget(MaterialApp(
      onGenerateRoute: (_) => MaterialPageRoute(
        settings: const RouteSettings(arguments: {'subscriptionId': 'sub-1'}),
        builder: (_) => PaymentScreen(saveRequest: (id) async {
          saved = id;
        }),
      ),
      routes: {'/feedback': (_) => const Scaffold(body: Text('Feedback'))},
    ));
    await tester.ensureVisible(find.text('Pay'));
    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    final fields = find.byType(TextFormField);
    for (final entry in {0: '12345', 1: '4242424242424242', 3: '123'}.entries) {
      await tester.ensureVisible(fields.at(entry.key));
      await tester.enterText(fields.at(entry.key), entry.value);
    }
    await tester.ensureVisible(find.text('Pay'));
    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    expect(find.text('Enter Card Holder Name'), findsOneWidget);
    expect(saved, isNull);

    for (final entry in {
      1: '-4242424242424242',
      3: '103',
    }.entries) {
      await tester.ensureVisible(fields.at(entry.key));
      await tester.enterText(fields.at(entry.key), entry.value);
    }
    String inputAt(int index) =>
        tester.widget<TextFormField>(fields.at(index)).controller!.text;
    expect(inputAt(1), '4242424242424242');
    expect(inputAt(3), '103');
    await tester.ensureVisible(fields.at(1));
    await tester.enterText(fields.at(1), '4242424242424240');
    expect(inputAt(1), '4242424242424240');
    await tester.ensureVisible(fields.first);
    await tester.enterText(fields.first, 'Test User');
    await tester.ensureVisible(find.text('Pay'));
    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    expect(find.text('Enter Expiry Date'), findsOneWidget);
    expect(saved, isNull);
    await tester.ensureVisible(fields.at(2));
    expect(
        tester.widget<TextFormField>(fields.at(2)).controller!.text, isEmpty);
    tester.widget<TextFormField>(fields.at(2)).controller!.text = '09/12/2020';
    await tester.ensureVisible(find.text('Pay'));
    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    expect(find.text('This card has expired. Choose today or a future date.'),
        findsOneWidget);
    expect(saved, isNull);
    await tester.ensureVisible(fields.at(2));
    await tester.tap(fields.at(2));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    final picker =
        tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));
    final now = DateTime.now();
    final first = DateUtils.dateOnly(now);
    expect(picker.firstDate, first);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(inputAt(2), expiryLabel(first));
    final security = tester.widget<TextFormField>(fields.at(3));
    expect(security.validator!('000'), 'Enter a valid CVV');
    expect(security.validator!('-12'), 'Enter 3 digits');
    expect(security.validator!('123'), isNull);
    security.controller!.text = '000';
    await tester.ensureVisible(find.text('Pay'));
    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    expect(find.text('Enter a valid CVV'), findsOneWidget);
    security.controller!.text = '123';
    await tester.ensureVisible(find.text('Pay'));
    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    expect(saved, 'sub-1');
  });
}
