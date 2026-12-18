import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitvisions/screens/history_screen.dart';
import 'package:fitvisions/screens/admin_plans_screen.dart';
import 'package:fitvisions/screens/notifications_screen.dart';
import 'package:fitvisions/screens/revenue_screen.dart';
import 'prototype_layout_test.dart' show records;

void main() {
  test('Plan duplicates ignore case, spaces and Arabic diacritics', () {
    expect(planKey(' Basic   Plan '), planKey('basic plan'));
    expect(planKey('باقة ذهبيّة'), planKey('باقة ذهبية'));
    expect(planKey('Basic'), isNot(planKey('Premium')));
  });
  test('Notification points to its exact record including underscores', () {
    expect(notificationTarget('generated_abc_123'), ('history', 'abc_123'));
    for (final prefix in ['payment', 'renewal', 'expired', 'reminder']) {
      expect(notificationTarget('${prefix}_abc_123'), ('payments', 'abc_123'));
    }
    expect(notificationTarget('generated_../other'), isNull);
  });
  test('Revenue rolls into next month at midnight in Oman', () {
    expect(omanDate(Timestamp.fromDate(DateTime.utc(2026, 12, 31, 20))),
        DateTime(2027));
  });
  testWidgets(
      'History keeps clear in the header and confirms one adjacent delete',
      (tester) async {
    final snapshot = records([
      {'title': 'First result', 'kind': 'avatar', 'previewBase64': ''},
      {'kind': 'avatar', 'title': 'Second result'}
    ]);
    await tester.pumpWidget(
        MaterialApp(home: HistoryScreen(history: Stream.value(snapshot))));
    await tester.pumpAndSettle();
    final edit = tester.getCenter(find.byTooltip('Edit'));
    final remove = tester.getCenter(find.byTooltip('Delete').first);
    expect((edit.dx - remove.dx).abs(), lessThanOrEqualTo(49));
    expect(edit.dy, remove.dy);
    expect(tester.getCenter(find.text('Clear history')).dy,
        lessThan(tester.getCenter(find.byType(TextField)).dy));
    final style = tester.widget<Text>(find.text('First result')).style!;
    expect(style.fontFamily, 'TimesNewRoman');
    expect(style.fontWeight, FontWeight.normal);
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete from history (1)'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Second result'), findsOneWidget);
  });
  testWidgets(
      'Search highlights matches and deletion confirmation only counts filtered items',
      (tester) async {
    final snapshot = records([
      {'kind': 'avatar', 'title': 'Dress + dress'},
      {'kind': 'avatar', 'title': 'Avatar'}
    ]);
    await tester.pumpWidget(
        MaterialApp(home: HistoryScreen(history: Stream.value(snapshot))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear history'));
    await tester.pumpAndSettle();
    expect(find.text('Delete from history (2)'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'dress');
    await tester.pumpAndSettle();
    final label = tester.widget<Text>(find.textContaining('Dress + dress'));
    final spans = (label.textSpan! as TextSpan).children!.cast<TextSpan>();
    expect(spans.where((s) => s.style?.backgroundColor != null), hasLength(2));
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Delete from history (1)'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Dress + dress'), findsOneWidget);
  });
}
