import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitvisions/screens/create_clothes_screen.dart';
import 'package:fitvisions/screens/ai_generation_screen.dart';
import 'package:fitvisions/services/dress_reference.dart';
import 'package:fitvisions/services/traditional_outfit_policy.dart';

void main() {
  for (final type in ['Dress', 'Other outfits']) {
    testWidgets(
        '$type passes an actual dress reference without Omani templates',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(home: CreateClothesScreen()));
      final dynamic state = tester.state(find.byType(CreateClothesScreen));
      state.setState(() {
        state.answers.addAll(<String, String>{
          'Gender / clothing style': 'Female',
          'Age group': 'Adult (18–29)',
          'Occasion': 'Eid',
          'Outfit type': type,
          'Favourite colour': 'Pink',
          'Silhouette': 'A-line',
          'Length': 'Long'
        });
        state.reviewing = true;
      });
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Create design'));
      await tester.tap(find.text('Create design'));
      await tester.pumpAndSettle();
      final screen =
          tester.widget<AiGenerationScreen>(find.byType(AiGenerationScreen));
      expect(screen.dressReference, isNotNull);
      expect(
          screen.dressReference!.asset, startsWith('images/dress_reference_'));
      expect(screen.photos, isEmpty);
      expect(screen.outfitDetails, contains('ONE contemporary dress'));
      expect(screen.outfitDetails, contains('head uncovered'));
      expect(screen.outfitDetails, isNot(contains('TRADITIONAL OMANI')));
    });
  }
  test('generic generation guard cannot inject regional pieces', () {
    expect(traditionalOutfitPolicy, isNot(contains('Kumma')));
    expect(traditionalOutfitPolicy, isNot(contains('Breesam')));
    expect(
        selectDesignDressReference({
          'Gender / clothing style': 'Female',
          'Outfit type': 'Formal suit'
        }),
        isNull);
    expect(
        selectDesignDressReference(
            {'Gender / clothing style': 'Male', 'Outfit type': 'Dress'}),
        isNull);
  });
}
