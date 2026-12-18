import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'prototype_layout_test.dart'
    show LayoutFirestore, LayoutCollection, records;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitvisions/screens/admin_users_screen.dart';

void main() {
  testWidgets('Sort registrations both ways with undated accounts last',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = LayoutFirestore();
    final users = LayoutCollection(), payments = LayoutCollection();
    when(() => db.collection('users')).thenReturn(users);
    when(() => db.collection('payments')).thenReturn(payments);
    when(() => users.snapshots()).thenAnswer((_) => Stream.value(records([
          {'firstName': 'Unknown'},
          {'firstName': 'Old', 'createdAt': Timestamp(100, 0)},
          {'firstName': 'New', 'createdAt': Timestamp(200, 0)},
        ])));
    when(() => payments.snapshots())
        .thenAnswer((_) => Stream.value(records([])));
    await tester.pumpWidget(MaterialApp(home: AdminUsersScreen(firestore: db)));
    await tester.pumpAndSettle();
    double y(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(y('New'), lessThan(y('Old')));
    expect(y('Old'), lessThan(y('Unknown')));
    await tester.tap(find.byType(DropdownButton<bool>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Oldest first').last);
    await tester.pumpAndSettle();
    expect(y('Old'), lessThan(y('New')));
    expect(y('New'), lessThan(y('Unknown')));
  });
}
