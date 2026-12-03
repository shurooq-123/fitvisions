import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:fitvisions/services/omani_outfit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Ten distinct male references load as individual garment crops',
      () async {
    expect(omaniMaleReferences.length, 10);
    expect(omaniMaleReferences.map((r) => r.id).toSet().length, 10);
    for (final ref in omaniMaleReferences) {
      final codec = await ui.instantiateImageCodec(await ref.imageBytes());
      final frame = await codec.getNextFrame();
      expect(frame.image.height, greaterThan(frame.image.width));
      expect(ref.gender, 'Male');
      frame.image.dispose();
      codec.dispose();
    }
  });
  test('Regional references load and remain separated by outfit', () async {
    for (final ref in regionalOutfitReferences) {
      expect(await ref.imageBytes(), isNotEmpty);
    }
    for (final type in femaleRegionalOutfits) {
      expect(
          (selectOmaniFemaleReference({'Outfit type': type})
                  as RegionalOutfitReference)
              .outfit,
          type);
    }
    final rules = omaniOutfitInstructions(false, {
      'Outfit type': dhofariClothes,
      'Mafraq head jewellery': 'Yes',
      'Rings': 'No'
    });
    expect(rules, contains('long trailing back hem'));
    expect(rules, contains('Include gold mafraq'));
    expect(rules, contains('Do not include gold rings'));
    expect(omaniOutfitInstructions(false, {}),
        contains('same base colour as the sirwal'));
  });
  test('Product instructions separate clothing from avatar jewellery', () {
    for (final type in femaleRegionalOutfits) {
      final prompt = omaniProductInstructions(false, {'Outfit type': type});
      expect(prompt, contains('No person or mannequin'));
      expect(prompt, contains('No jewellery'));
      expect(prompt, contains('Photorealistic'));
    }
  });
  test('Omani product applies shared trouser and embroidered lihaf colour', () {
    final prompt = omaniProductInstructions(false, {
      'Outfit type': traditionalOmaniClothes,
      'Favourite colour': 'Orange',
      'Sirwal and lihaf colour': 'Emerald'
    });
    expect(prompt, contains('Both sirwal and lihaf must be Emerald'));
    expect(prompt, contains('independently of the dishdasha colour'));
    expect(prompt, contains('embroidered, never plain'));
  });
  test('Fabric and embroidery select appropriate reference', () {
    final ref = selectOmaniMaleReference({
      'Fabric': 'Wool',
      'Dishdasha embroidery': 'Contrasting cotton stitching'
    });
    expect(ref.id, 'OM-M08');
    expect(omaniMaleFabrics, isNot(contains('Lined lace')));
    expect(omaniFemaleFabrics,
        containsAll(['Breesam (silk)', 'Silk', 'Lined lace', 'Velvet']));
    expect(omaniReferencePaths(false, {}), isEmpty);
    expect(omaniOutfitInstructions(false, {'Fabric': 'Lined lace'}),
        contains('opaque lining'));
  });
}
