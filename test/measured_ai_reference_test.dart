import 'package:fitvisions/services/ai_generation_service.dart';
import 'package:flutter/material.dart';
import 'package:fitvisions/services/avatar_prompt.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitvisions/screens/ai_generation_screen.dart';
import 'package:fitvisions/services/body_size_presets.dart';
import 'package:fitvisions/services/measurement_avatar.dart';

void main() {
  test('Clothing detection supports both legacy and two-piece responses', () {
    expect(AiGenerationService.clothingInfo({'category': 'unisex'}).twoPiece,
        isFalse);
    expect(
        AiGenerationService.clothingInfo(
            {'category': 'female', 'twoPiece': true}),
        (category: 'female', twoPiece: true));
  });

  testWidgets('Two garments stay separate and do not displace the portrait',
      (tester) async {
    final counts = <int>[];
    final prompts = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: AiGenerationScreen(
            title: 'Generate Avatar',
            prompt: '',
            avatar: true,
            measuredBodyReference: true,
            clothingPhoto: 'images/bridal_satin.png',
            secondClothingPhoto: 'images/bridal_satin.png',
            personalPhoto: 'images/bridal_satin.png',
            avatarGender: AvatarGender.female,
            measurements: const {
              'Height': '170',
              'Chest': '90',
              'Waist': '75',
              'Hips': '95'
            },
            generator: (prompt, photos) async {
              counts.add(photos.length);
              prompts.add(prompt);
              return photos.first;
            })));
    final dynamic state = tester.state(find.byType(AiGenerationScreen));
    await tester.runAsync(() async {
      await state.generate();
    });
    await tester.pump();
    expect(counts, [2, 4]);
    expect(prompts.last, contains('images 1 and 2'));
    expect(prompts.last,
        contains('Reference image 3 is the original personal face photo'));
    expect(prompts.last,
        isNot(contains('Image 1 supplies the entire visible outfit')));
  });

  test('A larger waist does not imply a larger chest or hips', () {
    const a = {
      'Height': '178',
      'Chest': '86',
      'Waist': '68',
      'Hips': '94',
      'Shoulders': '38'
    };
    final b = {...a, 'Waist': '114'};
    final prompt = avatarRefitPrompt(a, b, true, '', false);
    expect(prompt, contains('Waist circumference exceeds Chest by 28.0 cm'));
    expect(prompt, contains('Waist circumference exceeds Hips by 20.0 cm'));
    expect(prompt, isNot(contains('Change Chest')));
    expect(prompt, isNot(contains('Change Hips')));
    expect(
        cloudMeasuredAvatarPrompt(b,
            garment: null, hasClothing: true, hasPortrait: false),
        isNot(contains('a broad chest')));
  });
  test('Short large refit preserves outfit and distinguishes unchanged girths',
      () {
    const target = {
      'Height': '150',
      'Chest': '130',
      'Waist': '115',
      'Hips': '135'
    };
    final prompt = avatarRefitPrompt(
        {...target, 'Height': '180'}, target, true, '', false);
    expect(prompt, contains('Short, broad'));
    expect(prompt, contains('Change Height from 180.0 to 150.0'));
    expect(prompt, isNot(contains('Change Waist')));
    expect(prompt, contains('embroidery placement'));
    expect(statureShape(180, 130, 115, 135), isEmpty);
  });
  testWidgets('Mismatched clothing stops generation before any image request',
      (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
        home: AiGenerationScreen(
      title: 'Generate Avatar',
      prompt: '',
      avatar: true,
      measuredBodyReference: true,
      avatarGender: AvatarGender.male,
      clothingPhoto: 'images/bridal_satin.png',
      measurements: const {
        'Height': '180',
        'Chest': '100',
        'Waist': '82',
        'Hips': '106'
      },
      clothingClassifier: (_) async => 'female',
      generator: (_, photos) async {
        calls++;
        return photos.first;
      },
    )));
    await tester.runAsync(() async {
      await tester.tap(find.text('Generate'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.textContaining('does not match the selected gender'),
        findsOneWidget);
  });

  testWidgets(
      'Cloud avatar generates the measured body first and dresses it second',
      (tester) async {
    var generatorCalls = 0;
    final sentPrompts = <String>[];
    final referenceCounts = <int>[];
    String? action;
    bool hasPayment = false;
    await tester.pumpWidget(MaterialApp(
        routes: {
          '/subscription': (context) {
            final args = ModalRoute.of(context)!.settings.arguments
                as Map<String, dynamic>;
            action = args['avatarAction'] as String;
            return Scaffold(
              body: TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Return from subscription'),
              ),
            );
          },
        },
        home: AiGenerationScreen(
          title: 'Generate Avatar',
          prompt: '',
          avatar: true,
          measuredBodyReference: true,
          measurementsInInches: true,
          clothingPhoto: 'images/bridal_satin.png',
          personalPhoto: 'images/bridal_satin.png',
          avatarGender: AvatarGender.female,
          garmentType: AvatarGarment.longDress,
          size: '4XL',
          subscriptionCheck: () async => hasPayment,
          measurements: const {
            'Height': '170',
            'Weight': '65',
            'Chest': '132',
            'Waist': '114',
            'Hips': '138',
            'Shoulders': '53.5'
          },
          generator: (prompt, photos) async {
            generatorCalls++;
            sentPrompts.add(prompt);
            referenceCounts.add(photos.length);
            return photos.first;
          },
        )));
    await tester.runAsync(() async {
      await tester.tap(find.text('Generate'));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pump();
    expect(generatorCalls, 2);
    // Dressing retains the measured body, outfit, and original portrait.
    expect(referenceCounts, [2, 3]);
    expect(sentPrompts.first, contains('Reference image 0 is the face only'));
    expect(sentPrompts.first,
        contains('Reference image 1 is the measured body-shape guide'));
    expect(sentPrompts.first, contains('adult woman'));
    final sentPrompt = sentPrompts.last;
    expect(sentPrompt, contains('Selected chart size 4XL'));
    expect(sentPrompt, contains('Waist and abdomen circumference 114.0 cm'));
    expect(sentPrompt, contains('Shoulder width across the back 53.5 cm'));
    expect(sentPrompt, contains('prominent abdomen'));
    expect(sentPrompt, contains('one continuous skirt'));
    expect(sentPrompt, contains('Reference image 1 is the outfit only'));
    expect(sentPrompt, isNot(contains('Weight')));
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Your measurements'), findsOneWidget);
    expect(find.text('Waist'), findsOneWidget);
    expect(find.text('44.88 in'), findsOneWidget);
    final next = find.widgetWithIcon(IconButton, Icons.chevron_right);
    final previous = find.widgetWithIcon(IconButton, Icons.chevron_left);
    tester.widget<IconButton>(next).onPressed!();
    await tester.pumpAndSettle();
    expect(generatorCalls, 3);
    expect(referenceCounts.last, 2);
    expect(sentPrompts.last, contains('true right-side profile'));
    expect(sentPrompts.last, contains('sole authority for facial identity'));
    expect(find.text('Right'), findsOneWidget);
    tester.widget<IconButton>(previous).onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('Front'), findsOneWidget);
    tester.widget<IconButton>(next).onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('Right'), findsOneWidget);
    expect(generatorCalls, 3);
    Future<void> checkout(String label) async {
      final button = find.widgetWithText(ElevatedButton, label);
      tester.widget<ElevatedButton>(button).onPressed!();
      await tester.pumpAndSettle();
    }

    expect(find.text('Edit measurements / clothing'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Download'), findsNothing);
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    expect(find.text('Avatar options'), findsOneWidget);
    await checkout('Download');
    expect(action, 'download');
    await tester.tap(find.text('Return from subscription'));
    await tester.pumpAndSettle();
    expect(find.text('Edit measurements / clothing'), findsNothing);
    await checkout('Edit');
    expect(action, 'edit');
    hasPayment = true;
    await tester.tap(find.text('Return from subscription'));
    await tester.pumpAndSettle();
    expect(find.text('Edit measurements / clothing'), findsOneWidget);
    expect(find.text('Change clothing colour'), findsOneWidget);
    final height = tester.widget<TextField>(find.byType(TextField).first);
    expect(height.decoration?.suffixText, 'in');
    expect(height.controller?.text, '66.93');
    final unit = find.byType(DropdownButton<bool>);
    tester.widget<DropdownButton<bool>>(unit).onChanged!(false);
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TextField>(find.byType(TextField).first)
            .decoration
            ?.suffixText,
        'cm');
    expect(height.controller?.text, '170');
    tester.widget<DropdownButton<bool>>(unit).onChanged!(true);
    await tester.pumpAndSettle();
    expect(height.controller?.text, '66.93');
    await tester.enterText(find.byType(TextField).first, '68');
    await tester.runAsync(() async {
      tester
          .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Apply changes'))
          .onPressed!();
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    expect(generatorCalls, 3);
    expect(find.text('68.00 in'), findsOneWidget);
  });

  test('Every size sends actual chest, waist, hip and shoulder values', () {
    for (final row in avatarSizeRows) {
      final values = {
        'Height': '170',
        ...bodySizeMidpoints(row).map((key, value) => MapEntry(key, '$value')),
      };
      final prompt = cloudMeasuredAvatarPrompt(values,
          garment: AvatarGarment.separates,
          hasClothing: true,
          hasPortrait: false,
          size: row.first);
      expect(prompt, contains('Selected chart size ${row.first}'));
      expect(prompt, contains('Chest circumference ${values['Chest']} cm'));
      expect(prompt,
          contains('Waist and abdomen circumference ${values['Waist']} cm'));
      expect(prompt, contains('Hip circumference ${values['Hips']} cm'));
      expect(prompt,
          contains('Shoulder width across the back ${values['Shoulders']} cm'));
    }
  });

  test(
      'L through 5XL have distinct build guidance and height keeps camera scale',
      () {
    const fullness = [
      'slightly full',
      'moderately full',
      'A full build',
      'visibly full',
      'very full build with a prominent abdomen',
      'distinctly very full'
    ];
    for (final (index, row) in avatarSizeRows.skip(3).indexed) {
      final values = {
        'Height': '120',
        ...bodySizeMidpoints(row).map((key, value) => MapEntry(key, '$value')),
      };
      String prompt(double height, bool body) =>
          cloudMeasuredAvatarPrompt({...values, 'Height': '$height'},
              garment: null,
              hasClothing: !body,
              hasPortrait: false,
              bodyReference: body,
              size: row.first);
      expect(prompt(120, true), contains(fullness[index]));
      expect(prompt(120, true), contains('occupy about 41%'));
      expect(prompt(200, false), contains('occupy about 69%'));
      expect(prompt(200, false), contains('very tall adult'));
    }
  });

  test(
      'Both generations and every alternate angle request a blank face without a portrait',
      () {
    const values = {
      'Height': '170',
      'Chest': '132',
      'Waist': '114',
      'Hips': '138'
    };
    for (final isBody in [true, false]) {
      final prompt = cloudMeasuredAvatarPrompt(values,
          garment: AvatarGarment.longDress,
          hasClothing: !isBody,
          hasPortrait: false,
          bodyReference: isBody);
      expect(prompt, contains('smooth, blank face'));
    }
    for (final angle in AvatarViewAngle.values) {
      final prompt = cloudAvatarAnglePrompt(angle, hasPortrait: false);
      expect(prompt, contains(angle.direction));
      expect(prompt, contains('smooth, blank face'));
    }
  });

  test('Gender-selected avatars keep a featureless face without a portrait',
      () {
    final values = {
      'Height': '170',
      ...bodySizeMidpoints(avatarSizeRows.last)
          .map((key, value) => MapEntry(key, '$value')),
    };
    for (final gender in AvatarGender.values) {
      final body = cloudMeasuredAvatarPrompt(values,
          garment: null,
          hasClothing: false,
          hasPortrait: false,
          gender: gender,
          bodyReference: true,
          hasMeasurementGuide: true);
      expect(body, contains('fictional adult ${gender.subject}'));
      expect(body, contains('smooth, blank face'));
      expect(
          body, contains('Reference image 0 is the measured body-shape guide'));
      expect(
          body, contains('independently measured chest, shoulders and hips'));
      final outfit = cloudMeasuredAvatarPrompt(values,
          garment: null, hasClothing: true, hasPortrait: false, gender: gender);
      expect(outfit,
          contains('Read the garment type and length from the outfit photo'));
      expect(outfit, contains('Waist and abdomen circumference 122.0 cm'));
      expect(outfit, contains('smooth, blank face'));
    }
  });

  test('5XL avatar garment uses the selected torso and shoulder dimensions',
      () {
    final midpoints = bodySizeMidpoints(avatarSizeRows.last);
    expect(avatarSizeRows.last.first, '5XL');
    final input = {
      'Height': '170',
      for (final entry in midpoints.entries) entry.key: entry.value.toString(),
    };
    expect(validAvatarMeasurements(input), isTrue);
    expect(validAvatarMeasurements({...input, 'Height': '49.99'}), isFalse);
    final model = MeasurementAvatar(input, garment: AvatarGarment.longDress);
    expect(model.garmentTop, isNotEmpty);
    for (final entry in midpoints.entries) {
      expect(model.measured[entry.key], closeTo(entry.value, 1e-8));
    }
  });

  test('Every preset shapes the garment around its own dimensions', () {
    double lastWidth = 0;
    for (final row in avatarSizeRows) {
      final values = {
        'Height': '170',
        ...bodySizeMidpoints(row).map((key, value) => MapEntry(key, '$value')),
      };
      final model = MeasurementAvatar(values, garment: AvatarGarment.longDress);
      final width = model.loops['Waist']!.first.x * 2;
      expect(width, greaterThan(lastWidth), reason: row.first);
      lastWidth = width;
      for (final entry in model.measured.entries) {
        expect(entry.value, closeTo(double.parse(values[entry.key]!), 1e-8));
      }
    }
  });
}
