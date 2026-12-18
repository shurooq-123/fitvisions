import 'design_mannequin.dart';
import 'dress_reference.dart';

const omaniMaleFabrics = [
  'Cotton',
  'Cotton-polyester blend',
  'Polyester',
  'Wool',
];
const omaniFemaleFabrics = [
  'Breesam (silk)',
  'Silk',
  'Lined lace',
  'Cotton',
  'Velvet',
  'Cotton-silk blend',
  'No preference'
];
const omaniMaleEmbroidery = [
  'Tonal cotton stitching',
  'Contrasting cotton stitching',
  'Neckline and cuff embroidery',
  'No preference'
];
const omaniFemaleEmbroidery = [
  'Silk-thread embroidery',
  'Gold zari embroidery',
  'Silver zari embroidery',
  'Talli trim',
  'Beaded embroidery',
  'Subtle',
  'Decorative',
  'No preference'
];

class OmaniMaleReference extends DressReference {
  const OmaniMaleReference(String id, String colour, String fabric,
      this.embroidery, List<double> bounds)
      : super(
            id,
            'omani_male',
            'single dishdasha',
            colour,
            'Ankle length',
            'Loose',
            'Collarless',
            'Long sleeves',
            fabric,
            'Omani dishdasha',
            bounds);
  final String embroidery;
  @override
  String get asset => 'images/omani_male_references.png';
  @override
  String get gender => 'Male';
  @override
  String get type => 'Omani dishdasha';
  @override
  String get description =>
      '$id: $colour Omani dishdasha, $fabric appearance, $embroidery. Collarless, long sleeves, ankle-length, short neck tassel. Synthetic design reference, not a historical specimen. User choices override reference colour.';
  @override
  int score(Map<String, String> answers) =>
      (answers['Fabric'] == fabric ? 10 : 0) +
      (answers['Favourite colour'] == colour ? 3 : 0);
}

const omaniMaleReferences = <OmaniMaleReference>[
  OmaniMaleReference(
      'OM-M01', 'White', 'Cotton', 'Tonal cotton stitching', [0, 0, .2, .5]),
  OmaniMaleReference('OM-M02', 'Ivory', 'Cotton',
      'Contrasting cotton stitching', [.2, 0, .4, .5]),
  OmaniMaleReference(
      'OM-M03', 'Blue', 'Cotton', 'Tonal cotton stitching', [.4, 0, .6, .5]),
  OmaniMaleReference('OM-M04', 'White', 'Cotton-polyester blend',
      'Tonal cotton stitching', [.6, 0, .8, .5]),
  OmaniMaleReference('OM-M05', 'Beige', 'Cotton-polyester blend',
      'Contrasting cotton stitching', [.8, 0, 1, .5]),
  OmaniMaleReference('OM-M06', 'Grey', 'Cotton-polyester blend',
      'Neckline and cuff embroidery', [0, .5, .2, 1]),
  OmaniMaleReference(
      'OM-M07', 'Charcoal', 'Wool', 'Tonal cotton stitching', [.2, .5, .4, 1]),
  OmaniMaleReference('OM-M08', 'Navy', 'Wool', 'Contrasting cotton stitching',
      [.4, .5, .6, 1]),
  OmaniMaleReference('OM-M09', 'Cream', 'Wool', 'Neckline and cuff embroidery',
      [.6, .5, .8, 1]),
  OmaniMaleReference('OM-M10', 'White', 'Cotton',
      'Neckline and cuff embroidery', [.8, .5, 1, 1]),
];
OmaniMaleReference selectOmaniMaleReference(Map<String, String> answers) {
  final ranked = omaniMaleReferences.toList()
    ..sort((a, b) {
      final comparison = b.score(answers).compareTo(a.score(answers));
      return comparison != 0 ? comparison : a.id.compareTo(b.id);
    });
  return ranked.first;
}

const dhofariClothes = 'Dhofari outfit';
const mukhawarClothes = 'Mukhawar';
const femaleRegionalOutfits = [
  traditionalOmaniClothes,
  dhofariClothes,
  mukhawarClothes
];

const traditionalOmaniClothes = 'Traditional Omani clothes';

// FV | Find matching outfit photos
List<String> omaniReferencePaths(bool male, Map<String, String> answers) {
  if (!male) return [];
  final mussar = answers['Headwear'] == 'Kumma with Mussar';
  return [
    if (mussar)
      answers['Mussar pattern'] == 'Plain'
          ? 'images/omani_mussar_beige_user.png'
          : 'images/omani_mussar_multicolour_user.png'
    else
      'images/omani_kumma_worn_user.png',
  ];
}

// FV | Describe the selected Omani outfit
String omaniOutfitInstructions(bool male, Map<String, String> answers) {
  if (!male) {
    final accessories = <String>[];
    for (final entry in {
      'Mafraq head jewellery':
          'gold mafraq head jewellery along the centre hair parting and forehead, positioned as in the reference',
      'Necklace': 'a traditional gold necklace on the chest',
      'Bangles': 'traditional gold banajri bangles around the wrists',
      'Rings': 'gold rings on the fingers',
    }.entries) {
      accessories.add(
          '${answers[entry.key] == 'Yes' ? 'Include' : 'Do not include'} ${entry.value}.');
    }
    final cut = switch (answers['Outfit type']) {
      dhofariClothes =>
        'DHOFARI WOMEN OUTFIT: flowing velvet dress, ankle-length front and a long trailing back hem. Embroidery on chest, neckline, sleeves, lower hem and train. Keep the train visible. $dhofariConstruction',
      mukhawarClothes =>
        'MUKHAWAR: long flowing dress in the chosen silk, crepe or lined chiffon, with coloured fabric patterns and embroidery on chest and sleeves. Add a matching head scarf in colours from the fabric. $mukhawarConstruction',
      _ =>
        'OMANI WOMEN THREE-PIECE OUTFIT: knee-length or just-below-knee embroidered dishdasha, separate visible sirwal with embroidered lower legs, and lihaf on the head and shoulders. The lihaf MUST have the same base colour as the sirwal. ${omaniLihafInstructions(answers)} $omaniBreesamDetails Match reference embroidery placement on chest, cuffs and lower hem. Do not replace with an ankle-length gown. No Dhofari trailing hem; keep the embroidered sirwal legs clearly visible.',
    };
    return '$cut Fabric: ${answers['Fabric'] ?? ''}. Embroidery: ${answers['Dress embroidery'] ?? ''}. '
        'Apply the selected colours. Keep the entire outfit and feet in frame. '
        'Use the reference for clothing and accessory construction only, not the model face, body measurements, phone, text or background. '
        'Respect the user body measurements. Use opaque lining for sheer fabric. ${accessories.join(' ')}';
  }

  final mussar = answers['Headwear'] == 'Kumma with Mussar';
  final bisht = answers['Bisht (optional)'] == 'Add bisht';
  return 'TRADITIONAL OMANI MEN’S OUTFIT. The two core pieces are a long-sleeved, '
      'ankle-length, collarless Omani dishdasha with a short neck tassel and an '
      'embroidered Omani kumma cap worn on the head. '
      '${mussar ? 'Wrap an Omani mussar around the head, fully covering the kumma underneath. Only the woven mussar is visible, not the embroidered cap. Preserve its Omani wrapped folds, not a separate exposed cap.' : 'Keep the Omani kumma clearly visible: SHORT, LOW-PROFILE brimless cylindrical sides with a circular top. Match the low cap in the worn reference; its visible side-wall height is approximately one third of its width, never a tall cylinder or elongated crown. structured white cotton, fine repeating coloured embroidery and small stitched eyelets on sides and crown. Visible white fabric between motifs, no solid-colour fill, no brim, pointed fez or knitted dome. No wrapped headwear.'} '
      '${bisht ? 'Add an open bisht over the dishdasha, keeping the dishdasha visible underneath.' : 'Wear the dishdasha without a bisht.'} '
      '${omaniHeadwearColours(answers)} Keep the head and ankle-length hem in frame. '
      'COMPOSITION: exactly one complete dressed mannequin. The selected kumma or mussar MUST be fitted directly ON ITS HEAD, never on the floor, beside the mannequin, floating, or displayed separately. Do not reproduce the reference display head as a second object. '
      'COLOUR LOCK: the farakha (neck tassel) belongs to the DISHDASHA, not the headwear. ${answers['Favourite colour'] != null && answers['Favourite colour'] != 'No preference' ? 'Dishdasha fabric AND the entire tassel are both ${answers['Favourite colour']}.' : 'Sample the tassel colour directly from the dishdasha fabric.'} Keep tassel threads, cord and stitched neck attachment in that exact same hue and shade, regardless of kumma embroidery or mussar colour. '
      'Fixed authentic Omani construction: plain fabric, fine cotton-thread stitching at neckline, chest opening and sleeve ends, with the short neck tassel (farakha) and stitching in the SAME colour as the dishdasha, never matched to the cap or mussar colour. No decorative floral, beaded, gold or silver embroidery. Fabric: ${answers['Fabric'] ?? 'Cotton'}. '
      '${bisht && answers['Bisht colour'] != null ? 'Bisht colour: ${answers['Bisht colour']}.' : ''} '
      'Do not replace the dishdasha with a shirt, visible trousers, a suit, or a different regional robe.';
}

class RegionalOutfitReference extends DressReference {
  const RegionalOutfitReference(String id, this.imageAsset, String colour,
      this.outfit, List<double> bounds)
      : super(
            id,
            'regional',
            'single outfit',
            colour,
            'Regional cut',
            'Loose',
            'Embroidered',
            'Long sleeves',
            'User-selected fabric',
            outfit,
            bounds);
  final String imageAsset;
  final String outfit;
  @override
  String get asset => imageAsset;
  @override
  String get description =>
      '$id: user-supplied $outfit clothing reference. Preserve its regional cut and embroidery placement; apply user colours, measurements and selected accessories. Ignore Instagram interface and model identity.';
}

DressReference selectOmaniFemaleReference(Map<String, String> answers) {
  final candidates = regionalOutfitReferences
      .where((r) =>
          r.outfit == (answers['Outfit type'] ?? traditionalOmaniClothes))
      .toList();
  // A close-up cannot establish the hem or train. Use full-length Dhofari
  // references as the primary construction guide, never the chest close-up.
  if (answers['Outfit type'] == dhofariClothes) {
    candidates.removeWhere((r) => r.id == 'dhofari-1');
  }
  if (answers['Outfit type'] == mukhawarClothes) {
    return candidates.firstWhere((r) => r.id == 'mukhawar-2');
  }
  return candidates.firstWhere((r) => r.colour == answers['Favourite colour'],
      orElse: () => candidates.first);
}

const regionalOutfitReferences = <RegionalOutfitReference>[
  RegionalOutfitReference(
      'omani-1',
      'images/omani_breesam_burgundy_reference.png',
      'Burgundy',
      traditionalOmaniClothes,
      [.285, .17, .715, .86]),
  RegionalOutfitReference('omani-2', 'images/omani_reference_2.png', 'Ivory',
      traditionalOmaniClothes, [.32, .04, .68, .96]),
  RegionalOutfitReference(
      'omani-3',
      'images/omani_breesam_yellow_reference.png',
      'Mustard',
      traditionalOmaniClothes,
      [.285, .17, .715, .86]),
  RegionalOutfitReference(
      'omani-4',
      'images/omani_breesam_orange_reference.png',
      'Orange',
      traditionalOmaniClothes,
      [.285, .17, .715, .86]),
  RegionalOutfitReference('dhofari-1', 'images/dhofari_reference_1.png',
      'Emerald', dhofariClothes, [.32, .04, .68, .96]),
  RegionalOutfitReference('dhofari-2', 'images/dhofari_reference_2.png',
      'Emerald', dhofariClothes, [.32, .04, .68, .96]),
  RegionalOutfitReference('dhofari-3', 'images/dhofari_reference_3.png', 'Plum',
      dhofariClothes, [.32, .04, .68, .96]),
  RegionalOutfitReference('dhofari-4', 'images/dhofari_reference_4.png', 'Navy',
      dhofariClothes, [.32, .04, .68, .96]),
  RegionalOutfitReference('mukhawar-1', 'images/mukhawar_reference_1.png',
      'Pink', mukhawarClothes, [.285, .17, .715, .90]),
  RegionalOutfitReference(
      'mukhawar-2',
      'images/mukhawar_beadwork_reference.png',
      'Burgundy',
      mukhawarClothes,
      [.285, .17, .715, .90]),
  RegionalOutfitReference('mukhawar-3', 'images/mukhawar_reference_3.png',
      'Peach', mukhawarClothes, [.32, .04, .68, .96]),
  RegionalOutfitReference('mukhawar-4', 'images/mukhawar_reference_4.png',
      'Purple', mukhawarClothes, [.32, .04, .68, .96]),
  RegionalOutfitReference('mukhawar-5', 'images/mukhawar_reference_5.png',
      'Plum', mukhawarClothes, [.32, .04, .68, .96]),
];

// Product-stage instructions deliberately contain no wearer or jewellery.
// FV | Prepare instructions for the mannequin
String omaniProductInstructions(bool male, Map<String, String> answers) {
  final cut = male
      ? omaniOutfitInstructions(true, answers)
      : switch (answers['Outfit type']) {
          dhofariClothes =>
            'Dhofari velvet dress with an ankle-length front and a long rear train. Embroidery on chest, cuffs, lower hem and train. Arrange the train visibly alongside the dress. $dhofariConstruction',
          mukhawarClothes =>
            'Long flowing mukhawar in silk, crepe or lined chiffon, patterned fabric, embroidery on chest and sleeves, with a matching scarf. $mukhawarConstruction',
          _ =>
            'Three separate matching pieces: knee-length Omani dishdasha, sirwal trousers and lihaf. $omaniBreesamDetails The lihaf and sirwal MUST share the same base colour. ${omaniLihafInstructions(answers)} Preserve the reference chest panel, cuff and hem embroidery, and embroidered lower trouser legs. No Dhofari rear train; retain three distinct garments and visible sirwal legs.',
        };
  final embroideryColour = answers['Embroidery colour'];
  final threadRules = embroideryColour == 'Gold'
      ? 'Use gold thread for all embroidery, keeping the exact reference motifs and density.'
      : embroideryColour == 'Silver'
          ? 'Use silver thread for all embroidery, keeping the exact reference motifs and density.'
          : 'Use coordinated multicoloured embroidery threads, keeping the exact reference motifs and density.';
  return 'CLOTHING PRODUCT ONLY. $cut ${male ? '' : threadRules} MANDATORY REGIONAL IDENTITY: follow the supplied Omani reference, not a generic South Asian outfit. Do not substitute a Pakistani shalwar kameez, Indian kurta, sari, lehenga or anarkali. Do not add their collars, cuts, trouser shape or scarf draping. ${male ? '' : answers['Outfit type'] == traditionalOmaniClothes ? 'Preserve the rectangular elongated embroidered chest panel, knee-length hem, fitted embroidered sirwal ankles and embroidered lihaf with its reference drape.' : answers['Outfit type'] == dhofariClothes ? 'Preserve the loose velvet body, front hem at the ankle bones and visible long rear train.' : 'Preserve the long flowing mukhawar and matching scarf.'} Copy garment construction and embroidery placement from the supplied reference, ${male ? 'applying the selected fabric and colours.' : 'preserving the reference textile and changing only the selected fabric and embroidery colours.'} Mandatory embroidery is always present; never simplify or remove it. Ignore reference faces, bodies, jewellery, phones, text and backgrounds. ${designMannequinInstructions(male)} No jewellery. Photorealistic textile product photography.';
}

// FV | Match the sirwal and lihaf colors
String omaniLihafInstructions(Map<String, String> answers) {
  final colour = answers['Sirwal and lihaf colour'];
  return '${colour == null || colour == 'No preference' ? 'Choose a coordinated colour for both sirwal and lihaf.' : 'Both sirwal and lihaf must be $colour, independently of the dishdasha colour.'} '
      'Sirwal and lihaf MUST use the EXACT SAME base hue, shade and saturation, not merely coordinating colours. The dishdasha may have a different selected colour. '
      'The Omani lihaf MUST be embroidered, never plain: preserve the reference decorative embroidered border and scattered motifs, with coordinated metallic detailing. Follow the supplied Omani reference images for the three-piece construction and embroidery placement.';
}

// FV | Describe Breesam silk and beadwork
const omaniBreesamDetails =
    'WOMENS OMANI REFERENCE DETAILS: vivid richly patterned Breesam silk with visible lustre and woven floral/arabesque decoration across the fabric, never plain matte fabric. '
    'Preserve the elongated decorated chest panel, raised SHAK beads/crystals on chest and cuffs, the ornate lower dishdasha border, fitted sirwal ankle panels with dense geometric embroidery, and the embroidered lihaf border and scattered motifs. '
    'Sirwal and lihaf have EXACTLY the same base hue and shade. Keep the knee-length dishdasha and both separate sirwal legs visible. These womens details never apply to mens dishdasha.';

// Construction constraints are shared by product design and virtual try-on.
// FV | Specify the Dhofari hem and train
const dhofariConstruction =
    'DHOFARI CONSTRUCTION ONLY: one continuous loose velvet dress, NOT a tunic-and-trousers set. '
    'NO visible trousers, sirwal, leggings, trouser cuffs or separate pant legs. '
    'The front hem reaches the ankles: its embroidered edge sits at the ankle bones. Cover the knees, shins and calves completely. Never a knee-length, midi, calf-length, mini or short-front high-low dress. Only the feet show below the front hem. '
    'The back extends onto the floor as a long attached velvet train, visible beside or behind the feet. '
    'Preserve the embroidered patterned border along the entire lower hem and train edge, '
    'as well as chest and sleeve-cuff embroidery. The bottom border must be visible, not plain or cropped. '
    'Follow the full-length Dhofari reference silhouette; do not borrow the Omani three-piece construction.';
// FV | Place Mukhawar beadwork on the chest and cuffs
const mukhawarConstruction =
    'MUKHAWAR CONSTRUCTION ONLY: one long flowing dress with a continuous skirt, '
    'NO visible sirwal, trousers, leggings or separate pant legs, and no Dhofari rear train. '
    'Preserve the reference fabric and prominent SHAK beadwork: dense raised floral crystals, beads and sequins around the neckline in a long chest panel, repeated on broad sleeve cuffs. This is sewn garment decoration, not removable jewellery; retain it even when jewellery is excluded. Keep the same motif placement and density as the supplied mukhawar beadwork reference, with a coordinated sheila. Do not substitute plain printed flowers for the raised chest and cuff beadwork.';

// FV | Keep kumma embroidery separate from mussar colors
String omaniHeadwearColours(Map<String, String> answers) {
  final kumma = answers['Kumma colour'];
  final mussar = answers['Mussar colour'];
  return [
    if (answers['Headwear'] == 'Kumma' &&
        kumma != null &&
        kumma != 'No preference')
      'Use $kumma for the kumma EMBROIDERY THREAD ONLY, over a WHITE cotton base with white clearly visible between the stitched motifs; never a solid $kumma cap.',
    if (answers['Headwear'] == 'Kumma with Mussar' &&
        mussar != null &&
        mussar != 'No preference')
      'Use $mussar as the mussar base colour; preserve its Omani wrapping; use only the pattern treatment specified below.',
    if (answers['Headwear'] == 'Kumma with Mussar') ...[
      'Use the supplied real mussar photograph for SHAPE: a close-fitting crown shaped by distinct DIAGONAL sloping fabric panels and overlapping angled folds (maylat), above several narrow stacked pleats (kasfat) across the forehead. Follow the photographed fold directions and slight asymmetry: forehead pleats overlap and gently slope toward the temples; the upper panels cross diagonally rather than forming a smooth dome. Show each folded edge with fine natural shadow and crisp textile detail. No smooth inflated dome, flat printed imitation of folds, or tall stacked turban. Preserve these three-dimensional folds equally for plain and patterned fabric. Short tucked cloth ends only; no tall turban, exposed kumma, agal or draped ghutra. Ignore the display head and background.',
      answers['Mussar pattern'] == 'Plain'
          ? 'PLAIN MUSSAR: solid selected base colour, NO paisley, floral motifs, contrasting embroidery or decorative print. The reference supplies wrapping geometry ONLY; remove its motifs while retaining realistic fabric texture and folds.'
          : 'PATTERNED MUSSAR: preserve the reference woven paisley/floral motifs and folded Omani silhouette. Pattern colour: ${answers['Mussar pattern colour'] ?? 'coordinated multicoloured'}. Keep the selected base colour visible between motifs.',
    ],
    'Headwear colours are independent of the dishdasha colour.',
  ].join(' ');
}

// Original user photographs remain intact; send only the headwear ROI to AI.
class OmaniHeadwearReference extends DressReference {
  const OmaniHeadwearReference(this.path, List<double> bounds)
      : super('headwear', '', '', '', '', '', '', '', '', '', bounds);
  final String path;
  @override
  String get asset => path;
}

const omaniHeadwearReferences = <OmaniHeadwearReference>[
  OmaniHeadwearReference(
      'images/omani_mussar_beige_user.png', [.23, .24, .91, .47]),
  OmaniHeadwearReference(
      'images/omani_mussar_multicolour_user.png', [.15, .27, .84, .52]),
  OmaniHeadwearReference(
      'images/omani_kumma_worn_user.png', [.24, .23, .78, .40]),
];
