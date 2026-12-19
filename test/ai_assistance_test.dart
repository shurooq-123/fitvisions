import 'dart:convert';
import 'package:fitvisions/services/avatar_gender.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitvisions/screens/ai_assistance_screen.dart';

String stylingAnswer() => jsonEncode({
      'looks': [
        for (var i = 1; i <= 3; i++)
          {
            'cut': 'Cut $i with comfortable hip ease.',
            'fabric': 'Crepe $i for a fluid drape.',
            'colours': 'Navy and cream $i'
          }
      ]
    });
void main() {
  testWidgets(
      'Arabic question links to history even if AI mentions other pages',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: AiAssistanceScreen(request: (_, __) async => 'Open profile.')));
    final input = find.byType(EditableText);
    await tester.ensureVisible(input);
    await tester.enterText(input, 'كيف أعدل الأفتار؟');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Send'));
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Open history'), findsOneWidget);
    expect(find.text('Open profile'), findsNothing);
  });

  testWidgets('Five requested FAQ chips send their selected question',
      (tester) async {
    String? question;
    await tester.pumpWidget(MaterialApp(
        routes: {
          '/subscription': (_) => const Scaffold(body: Text('Plans page'))
        },
        home: AiAssistanceScreen(request: (path, data) async {
          question = (data['messages'] as List).last['content'] as String;
          return 'Check the available plans in My Subscription.';
        })));
    for (final text in [
      'How can I create my avatar?',
      'How can I try on clothes virtually?',
      'How can I measure my body correctly?',
      'How can I find my recommended clothing size?',
      'What subscription plans are available?',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
    await tester
        .ensureVisible(find.text('What subscription plans are available?'));
    await tester.tap(find.text('What subscription plans are available?'));
    await tester.pumpAndSettle();
    expect(question, 'What subscription plans are available?');
    final link = find.text('View subscription plans');
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.text('Plans page'), findsOneWidget);
    Navigator.pop(tester.element(find.text('Plans page')));
    await tester.pumpAndSettle();
    expect(link, findsOneWidget);
  });

  testWidgets(
      'Recommendations show generated image with a short caption instead of the long answer',
      (tester) async {
    final image = File('images/bridal_satin.png').readAsBytesSync();
    await tester.pumpWidget(MaterialApp(
        home: AiAssistanceScreen(
            recommendations: true,
            initialGender: AvatarGender.female,
            initialMeasurements: const {
              'Height': '170',
              'Chest': '93',
              'Waist': '75',
              'Hips': '99'
            },
            clothingContext: 'Blue dress',
            request: (p, d) async => stylingAnswer(),
            imageGenerator: (prompt, refs) async {
              expect(prompt, contains('Crepe'));
              expect(prompt, contains('comfortable hip ease'));
              expect(prompt, contains('Render the specified cut'));
              expect(prompt, contains('selected Medium skin tone'));
              expect(prompt, contains('photorealistic adult'));
              return image;
            })));
    await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medium').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Get recommendations'));
    await tester.tap(find.text('Get recommendations'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNWidgets(3));
    for (var i = 1; i <= 3; i++) {
      expect(
          find.text('Cut: Cut $i with comfortable hip ease.'), findsOneWidget);
      expect(find.text('Fabric: Crepe $i for a fluid drape.'), findsOneWidget);
    }
    expect(find.text('Try on with my measurements'), findsNothing);
    expect(
        find.text(
            'Cuts and colours inspired by your measurements and skin tone.'),
        findsOneWidget);
    expect(find.text(stylingAnswer()), findsNothing);
  });

  testWidgets(
      'Related recommendations send prefilled measurements and selected garment',
      (tester) async {
    Map<String, dynamic>? sent;
    await tester.pumpWidget(MaterialApp(
        home: AiAssistanceScreen(
            recommendations: true,
            initialGender: AvatarGender.female,
            initialMeasurements: const {
              'Height': '170',
              'Chest': '93',
              'Waist': '75',
              'Hips': '99',
              'Shoulders': '40'
            },
            clothingContext: 'Blue dress, Female',
            request: (p, d) async {
              sent = d;
              return stylingAnswer();
            })));
    await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deep').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Get recommendations'));
    await tester.tap(find.text('Get recommendations'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Gender'), findsNothing);
    expect(find.text('Waist: 75 cm'), findsOneWidget);
    expect(sent!['skinTone'], 'Deep');
    expect(sent!['gender'], 'female');
    expect(sent!['preferences'], contains('exact same clothing category'));
    expect(sent!['measurements']['Shoulders'], '40');
    expect(sent!['measurements']['Waist'], '75');
    expect(sent!['preferences'], contains('Blue dress'));
    expect(find.text('Cut: Cut 1 with comfortable hip ease.'), findsOneWidget);
    expect(find.text('Fabric: Crepe 1 for a fluid drape.'), findsOneWidget);
    expect(sent!['structuredLooks'], true);
  });

  testWidgets('Chat sends context and preserves failed question for retry',
      (tester) async {
    var calls = 0;
    await tester.pumpWidget(
        MaterialApp(home: AiAssistanceScreen(request: (path, input) async {
      calls++;
      expect(path, '/chat');
      expect((input['messages'] as List).last['content'], 'Upload help');
      if (calls == 1) throw Exception('Offline');
      return 'Tap clothing photo and select Camera or Gallery.';
    })));
    await tester.enterText(find.byType(TextField), 'Upload help');
    await tester.ensureVisible(find.text('Send'));
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Upload help'), findsOneWidget);
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(
        find.text('Tap clothing photo and select Camera or Gallery.',
            findRichText: true),
        findsOneWidget);
    expect(calls, 2);
  });
  testWidgets('Recommendation form prevents empty measurements from calling AI',
      (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
        home: AiAssistanceScreen(
            recommendations: true,
            request: (p, d) async {
              calls++;
              return 'Advice';
            })));
    await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medium').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Get recommendations'));
    await tester.tap(find.text('Get recommendations'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(
        find.text(
            'Save valid measurements in Generate Avatar before requesting recommendations.'),
        findsWidgets);
  });
  testWidgets('Legacy designs require a category before AI runs',
      (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
        home: AiAssistanceScreen(
      recommendations: true,
      designRecommendations: true,
      request: (path, data) async {
        calls++;
        return stylingAnswer();
      },
    )));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deep').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Get recommendations'));
    await tester.tap(find.text('Get recommendations'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.text('Select Female or Male.'), findsWidgets);
  });
}
