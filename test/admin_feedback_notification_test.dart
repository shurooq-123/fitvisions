import 'package:fitvisions/screens/admin_activity_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'prototype_layout_test.dart'
    show LayoutFirestore, LayoutCollection, LayoutQuery, records;

void main() {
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
