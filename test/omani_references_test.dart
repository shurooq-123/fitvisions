import 'dart:ui' as ui;
import 'package:fitvisions/services/avatar_prompt.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitvisions/services/omani_outfit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'Original portrait overrides synthetic face and outfit photo overrides labels',
      () {
    final prompt = cloudMeasuredAvatarPrompt(
      {'Height': '170', 'Chest': '90', 'Waist': '75', 'Hips': '100'},
      garment: null,
      hasClothing: true,
      hasPortrait: true,
    );
    expect(prompt, contains('BODY GEOMETRY AND POSE ONLY'));
    expect(
        prompt, contains('must be replaced with the original portrait face'));
    expect(prompt,
        contains('uploaded clothing photo overrides generic garment labels'));
    expect(prompt, contains('otherwise add none'));
    expect(prompt, isNot(contains('retain its kumma')));
    expect(cloudAvatarAnglePrompt(AvatarViewAngle.right, hasPortrait: true),
        contains('Reference image 1 is the ORIGINAL portrait'));
  });
  test('Low kumma stays on head and tassel follows dishdasha, not cap', () {
    final prompt = omaniProductInstructions(true, {
      'Headwear': 'Kumma',
      'Kumma colour': 'Red',
      'Favourite colour': 'White',
    });
    expect(prompt, contains('SHORT, LOW-PROFILE'));
    expect(prompt, contains('ON ITS HEAD'));
    expect(prompt,
        contains('Dishdasha fabric AND the entire tassel are both White'));
    expect(prompt, contains('Red for the kumma EMBROIDERY THREAD ONLY'));
  });
  test('Mussar reference is selected without a bisht and never sends a kumma',
      () {
    final paths = omaniReferencePaths(true, {
      'Headwear': 'Kumma with Mussar',
      'Bisht (optional)': 'No bisht',
      'Mussar pattern': 'Plain',
    });
    expect(paths, ['images/omani_mussar_beige_user.png']);
    final prompt = omaniHeadwearColours({
      'Headwear': 'Kumma with Mussar',
      'Mussar pattern': 'Plain',
      'Mussar colour': 'Beige',
      'Kumma colour': 'Red',
    });
    expect(prompt, contains('NO paisley'));
    expect(prompt, contains('pleats (kasfat)'));
    expect(prompt, contains('angled folds (maylat)'));
    expect(prompt, contains('equally for plain and patterned fabric'));
    expect(prompt, isNot(contains('Red')));
    expect(omaniReferencePaths(true, {'Headwear': 'Kumma'}),
        ['images/omani_kumma_worn_user.png']);
  });
  test('Real user headwear crops decode independently of screenshot UI',
      () async {
    for (final ref in omaniHeadwearReferences) {
      final codec = await ui.instantiateImageCodec(await ref.imageBytes());
      final frame = await codec.getNextFrame();
      expect(frame.image.width, greaterThan(frame.image.height));
      frame.image.dispose();
      codec.dispose();
    }
  });
  test('Personal face reference has the correct index with and without clothes',
      () {
    for (final clothing in [true, false]) {
      final prompt = cloudMeasuredAvatarPrompt(
        {'Height': '170', 'Chest': '90', 'Waist': '75', 'Hips': '100'},
        garment: null,
        hasClothing: clothing,
        hasPortrait: true,
      );
      expect(
          prompt,
          contains(
              'Reference image ${clothing ? 2 : 1} is the original personal face photo'));
      expect(prompt, isNot(contains('smooth, blank face')));
    }
  });
  test('Regional avatar prompt fits the bridge input budget', () {
    final prompt = cloudMeasuredAvatarPrompt(
      {
        'Height': '170',
        'Chest': '140',
        'Waist': '122',
        'Hips': '146',
        'Shoulders': '56.5'
      },
      garment: null,
      hasClothing: true,
      hasPortrait: true,
      gender: AvatarGender.female,
    );
    // Reserve 1000 characters for the service background and lighting suffix.
    expect(
        prompt.length + regionalTryOnAccessories.length + 1000, lessThan(6000));
  });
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
      expect(prompt, contains('mannequin with a complete head'));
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
  test('Dhofari uses a full-length reference even for its default colour', () {
    for (final colour in ['Emerald', 'No preference', 'Pink']) {
      final ref = selectOmaniFemaleReference({
        'Outfit type': dhofariClothes,
        'Favourite colour': colour,
      });
      expect(ref.id, 'dhofari-2');
    }
    final prompt =
        omaniProductInstructions(false, {'Outfit type': dhofariClothes});
    expect(prompt, contains('NO visible trousers'));
    expect(prompt, contains('front hem reaches the ankles'));
    expect(prompt, contains('edge sits at the ankle bones'));
    expect(prompt, contains('Cover the knees, shins and calves completely'));
    expect(prompt, isNot(contains('shorter front')));
    expect(prompt, contains('entire lower hem and train edge'));
    expect(prompt, contains('long attached velvet train'));
    final mukhawar =
        omaniProductInstructions(false, {'Outfit type': mukhawarClothes});
    expect(mukhawar, contains('no Dhofari rear train'));
    expect(mukhawar, contains('NO visible sirwal'));
  });
  test('Fabric selects reference and obsolete embroidery cannot change it', () {
    final ref = selectOmaniMaleReference({
      'Fabric': 'Wool',
      'Dishdasha embroidery': 'Contrasting cotton stitching'
    });
    expect(ref.id, 'OM-M07');
    expect(ref.id, selectOmaniMaleReference({'Fabric': 'Wool'}).id);
    expect(omaniMaleFabrics, isNot(contains('Lined lace')));
    expect(omaniFemaleFabrics,
        containsAll(['Breesam (silk)', 'Silk', 'Lined lace', 'Velvet']));
    expect(omaniReferencePaths(false, {}), isEmpty);
    expect(omaniOutfitInstructions(false, {'Fabric': 'Lined lace'}),
        contains('opaque lining'));
  });
}
