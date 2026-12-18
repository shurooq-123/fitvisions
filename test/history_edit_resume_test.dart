import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitvisions/screens/ai_generation_screen.dart';

void main() {
  testWidgets(
      'Two-piece history edit sends independent upper and lower colours',
      (tester) async {
    final bytes = File('images/bridal_satin.png').readAsBytesSync();
    String? sent;
    await tester.pumpWidget(MaterialApp(
        home: AiGenerationScreen(
            title: 'Edit clothing design',
            prompt: 'Preserve outfit',
            avatar: false,
            twoPiece: true,
            compactDesignResult: true,
            openHistoryEditor: true,
            initialOutput: bytes,
            subscriptionCheck: () async => true,
            generator: (prompt, photos) async {
              sent = prompt;
              return bytes;
            })));
    await tester.pumpAndSettle();
    for (final option in [find.text('Blue').first, find.text('Red').last]) {
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      await tester.tap(option);
      await tester.pumpAndSettle();
    }
    final dynamic state =
        tester.state(find.byType(AiGenerationScreen, skipOffstage: false));
    await state.generate(edit: true);
    await tester.pumpAndSettle();
    expect(sent, contains('Set the Top colour to Blue'));
    expect(sent, contains('Set the Bottoms colour to Red'));
  });

  testWidgets(
      'History avatar edits preserve saved image reference and accept body measurements without weight',
      (tester) async {
    final bytes = File('images/bridal_satin.png').readAsBytesSync();
    String? sent;
    int references = 0;
    await tester.pumpWidget(MaterialApp(
        home: AiGenerationScreen(
            title: 'Edit avatar',
            prompt: 'Preserve outfit',
            avatar: true,
            openHistoryEditor: true,
            initialOutput: bytes,
            measurements: const {
              'Height': '170',
              'Chest': '90',
              'Waist': '75',
              'Hips': '95'
            },
            subscriptionCheck: () async => true,
            generator: (prompt, photos) async {
              sent = prompt;
              references = photos.length;
              return bytes;
            })));
    await tester.pumpAndSettle();
    expect(find.text('Describe your changes'), findsNothing);
    final preview = find.byKey(const ValueKey('editor-image-preview'));
    expect(preview, findsOneWidget);
    final image = tester.widget<Image>(
        find.descendant(of: preview, matching: find.byType(Image)));
    expect((image.image as MemoryImage).bytes, orderedEquals(bytes));
    final dynamic state =
        tester.state(find.byType(AiGenerationScreen, skipOffstage: false));
    state.measures['Waist'].text = '1';
    state.editMeasurement('Waist', '1');
    await tester.runAsync(() async {
      await state.generate(edit: true);
    });
    expect(sent, isNull);
    state.measures['Waist'].text = '85';
    state.editMeasurement('Waist', '85');
    await tester.runAsync(() async {
      await state.generate(edit: true);
    });
    await tester.pump();
    expect(sent, isNull);
    expect(references, 0);
    expect(state.resultMeasurements['Waist'], '85');
    expect(state.resizeSource, same(bytes));
    expect(state.previousAvatar, same(bytes));
    expect(state.previousValues['Waist'], '75');
    final comparison = find.byKey(const ValueKey('measurement-comparison'),
        skipOffstage: false);
    expect(comparison, findsOneWidget);
    expect(
        find.descendant(
            of: comparison,
            matching: find.byType(Image, skipOffstage: false),
            skipOffstage: false),
        findsNWidgets(2));
    state.measures['Waist'].text = '75';
    state.editMeasurement('Waist', '75');
    await tester.runAsync(() async {
      await state.generate(edit: true);
    });
    expect(state.output, same(bytes));
  });
}
