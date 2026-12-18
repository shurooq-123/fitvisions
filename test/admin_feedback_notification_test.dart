import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitvisions/screens/admin_system_screen.dart';
import 'package:fitvisions/screens/admin_activity_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'prototype_layout_test.dart'
    show LayoutFirestore, LayoutCollection, LayoutQuery, records;

class _Metadata extends Mock implements SnapshotMetadata {}

void main() {
  testWidgets(
      'Opening notifications clears the feedback badge and saves seen IDs',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = LayoutFirestore(),
        collection = LayoutCollection(),
        query = LayoutQuery();
    final snapshot = records([
      {'uid': 'one', 'message': 'First review'}
    ]);
    final meta = _Metadata();
    when(() => meta.isFromCache).thenReturn(false);
    when(() => snapshot.metadata).thenReturn(meta);
    when(() => db.collection('feedback')).thenReturn(collection);
    when(() => collection.orderBy('createdAt', descending: true))
        .thenReturn(query);
    when(() => query.limit(25)).thenReturn(query);
    when(() => query.snapshots(includeMetadataChanges: true))
        .thenAnswer((_) => Stream.value(snapshot));
    when(() => query.snapshots()).thenAnswer((_) => Stream.value(snapshot));
    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: AdminFeedbackBell(db, 'testAdmin'))));
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
    await tester.tap(find.byIcon(Icons.notifications_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Received feedback'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
    expect(
        (await SharedPreferences.getInstance())
            .getStringList('admin.feedback.read.testAdmin'),
        ['sample-0']);
  });
  testWidgets('Manage system keeps reviews inside Feedback with filters',
      (tester) async {
    final db = LayoutFirestore(), collection = LayoutCollection();
    when(() => db.collection('feedback')).thenReturn(collection);
    when(() => collection.snapshots()).thenAnswer((_) => Stream.value(records([
          {'uid': 'one', 'message': 'Nice app', 'rating': 5}
        ])));
    await tester
        .pumpWidget(MaterialApp(home: AdminSystemScreen(firestore: db)));
    await tester.pumpAndSettle();
    expect(find.text('Nice app'), findsNothing);
    expect(tester.getTopLeft(find.text('Manage Subscription Plans')).dy,
        lessThan(tester.getTopLeft(find.text('Feedback')).dy));
    await tester.tap(find.text('Feedback'));
    await tester.pumpAndSettle();
    expect(find.text('Nice app'), findsOneWidget);
    await tester.tap(find.text('All ratings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 ★').last);
    await tester.pumpAndSettle();
    expect(find.text('No matching feedback'), findsOneWidget);
  });

  testWidgets('Received feedback opens only the tapped feedback record',
      (tester) async {
    final db = LayoutFirestore(),
        collection = LayoutCollection(),
        query = LayoutQuery();
    when(() => db.collection('feedback')).thenReturn(collection);
    when(() => collection.orderBy('createdAt', descending: true))
        .thenReturn(query);
    when(() => query.limit(25)).thenReturn(query);
    when(() => query.snapshots()).thenAnswer((_) => Stream.value(records([
          {'uid': 'first', 'message': 'First review'},
          {'uid': 'second', 'message': 'Second review'}
        ])));
    String? selected;
    await tester.pumpWidget(MaterialApp(
        home: AdminActivityScreen(db,
            openFeedback: (doc) => selected = doc.data()['message'])));
    await tester.pumpAndSettle();
    expect(find.text('Received feedback'), findsNWidgets(2));
    await tester.tap(find.text('Received feedback').last);
    await tester.pumpAndSettle();
    expect(selected, 'Second review');
  });
}
