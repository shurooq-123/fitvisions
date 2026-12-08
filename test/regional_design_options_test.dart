import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitvisions/screens/create_clothes_screen.dart';
import 'package:fitvisions/screens/ai_generation_screen.dart';
import 'package:fitvisions/services/omani_outfit.dart';
import 'package:fitvisions/services/graduation_design.dart';

void main() {
  testWidgets(
      'Headwear colours follow selection and hidden mussar colour is cleared',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CreateClothesScreen()));
    Future<void> select(String key, String value) async {
      final field = find.byKey(ValueKey(key));
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.pumpAndSettle();
      await tester.tap(find.text(value).last);
      await tester.pumpAndSettle();
    }

    await select('Gender / clothing style', 'Male');
    await select('Occasion', 'Eid');
    await select('Outfit type', traditionalOmaniClothes);
    await select('Headwear', 'Kumma');
    await select('Kumma colour', 'White');
    await select('Headwear', 'Kumma with Mussar');
    expect(find.byKey(const ValueKey('Kumma colour')), findsNothing);
    await select('Mussar colour', 'Red');
    await select('Mussar pattern', 'Patterned');
    await select('Mussar pattern colour', 'Multicoloured');
    await select('Mussar pattern', 'Plain');
    expect(find.byKey(const ValueKey('Mussar pattern colour')), findsNothing);
    final dynamic current = tester.state(find.byType(CreateClothesScreen));
    expect(current.answers['Mussar pattern colour'], isNull);

    final dynamic state = tester.state(find.byType(CreateClothesScreen));
    var prompt = omaniProductInstructions(
        true, Map<String, String>.from(state.designDetails));
    expect(
        prompt, isNot(contains('White for the kumma EMBROIDERY THREAD ONLY')));
    expect(state.answers['Kumma colour'], isNull);
    expect(prompt, contains('Red as the mussar base colour'));
    expect(prompt, contains('mannequin with a complete head'));
    expect(prompt, contains('independent of user body measurements'));
    await select('Headwear', 'Kumma');
    expect(find.byKey(const ValueKey('Mussar colour')), findsNothing);
    expect(state.answers['Mussar colour'], isNull);
    prompt = omaniProductInstructions(
        true, Map<String, String>.from(state.designDetails));
    expect(prompt, isNot(contains('Red as the mussar')));
  });
  testWidgets(
      'Omani and Dhofari details are automatic and switching clears graduation extras',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CreateClothesScreen()));
    Future<void> select(String key, String value) async {
      final f = find.byKey(ValueKey(key));
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pumpAndSettle();
      await tester.tap(find.text(value).last);
      await tester.pumpAndSettle();
    }

    await select('Gender / clothing style', 'Female');
    await select('Age group', 'Adult (18–29)');
    await select('Occasion', 'Graduation');
    await select('Outfit type', 'Graduation gown');
    await select('Graduation cap', 'Yes');
    await select('Graduation brooch', 'Yes');
    await select('Brooch colour', 'Silver');
    await select('Occasion', 'Eid');
    await select('Outfit type', traditionalOmaniClothes);
    for (final field in [
      'Fabric',
      'Dress embroidery',
      'Sleeves',
      'Length',
      'Graduation cap',
      'Brooch colour'
    ]) {
      expect(find.byKey(ValueKey(field)), findsNothing);
    }
    await select('Embroidery colour', 'Gold');
    await select('Favourite colour', 'Black');
    await select('Sirwal and lihaf colour', 'Black');
    final dynamic state = tester.state(find.byType(CreateClothesScreen));
    expect(state.designDetails['Graduation cap'], isNull);
    expect(state.designDetails['Fabric'], 'Breesam (silk)');
    await select('Outfit type', dhofariClothes);
    expect(state.designDetails['Fabric'], 'Velvet');
    expect(find.byKey(const ValueKey('Sirwal and lihaf colour')), findsNothing);
    await tester.ensureVisible(find.text('Review design'));
    await tester.tap(find.text('Review design'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create design'));
    await tester.tap(find.text('Create design'));
    await tester.pumpAndSettle();
    final screen =
        tester.widget<AiGenerationScreen>(find.byType(AiGenerationScreen));
    expect(screen.outfitDetails, contains('long rear train'));
    expect(screen.outfitDetails, contains('gold thread'));
    expect(screen.prompt, isNot(contains('Graduation cap: Yes')));
    expect(screen.outfitDetails, isNot(contains('ACADEMIC')));
    expect(screen.dressReference!.asset, contains('dhofari_reference'));
  });
  test(
      'Graduation without selected extras excludes them and always keeps long sleeves',
      () {
    final rules = graduationDesignInstructions({});
    expect(rules, contains('full-length long sleeves'));
    expect(rules, contains('NO embroidery'));
    expect(rules, contains('No mortarboard'));
    expect(rules, contains('No brooch'));
  });
}
