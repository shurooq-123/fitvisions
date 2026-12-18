import 'dart:ui' as ui;
import 'package:flutter/services.dart';

class DressReference {
  const DressReference(
      this.id,
      this.sheet,
      this.position,
      this.colour,
      this.length,
      this.cut,
      this.neckline,
      this.sleeves,
      this.fabric,
      this.style,
      this.bounds);
  final String id,
      sheet,
      position,
      colour,
      length,
      cut,
      neckline,
      sleeves,
      fabric,
      style;
  final List<double> bounds;
  String get asset => 'images/dress_reference_$sheet.png';
  String get gender => 'Female';
  String get type => 'Dress';
  String get fashionStyle => length == 'Short'
      ? 'Party'
      : fabric == 'Lace'
          ? 'Soft'
          : 'Evening';
  List<String> get occasions => sheet == 'white'
      ? ['Bridal dress', 'Wedding guest', 'Birthday']
      : ['Wedding guest', 'Birthday', 'Other'];
  String get description =>
      '$id: $colour $length $cut dress; $neckline neckline; $sleeves; $style. Fabric appearance: $fabric (estimated from image).';
  // FV | Score reference matches
  int score(Map<String, String> answers) {
    int score = 0;
    for (final pair in <String, String>{
      'Favourite colour': colour,
      'Length': length,
      'Silhouette': cut,
      'Neckline': neckline,
      'Sleeves': sleeves,
      'Fabric': fabric,
      'Style': fashionStyle
    }.entries) {
      if (answers[pair.key] == pair.value) {
        score += pair.key == 'Silhouette' ? 4 : 3;
      }
    }
    if (occasions.contains(answers['Occasion'])) score++;
    if (answers['Fit'] == 'Fitted' &&
        ['Bodycon', 'Mermaid', 'Sheath'].contains(cut)) {
      score += 2;
    }
    if (answers['Fit'] == 'Loose' && cut == 'A-line') score += 2;
    return score;
  }

  // Crop only the chosen garment at runtime, keeping the original collage intact.
  Future<Uint8List> imageBytes() async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final rect = ui.Rect.fromLTRB(
        bounds[0] * image.width,
        bounds[1] * image.height,
        bounds[2] * image.width,
        bounds[3] * image.height);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImageRect(image, rect,
        ui.Rect.fromLTWH(0, 0, rect.width, rect.height), ui.Paint());
    final picture = recorder.endRecording();
    final cropped =
        await picture.toImage(rect.width.ceil(), rect.height.ceil());
    final png = await cropped.toByteData(format: ui.ImageByteFormat.png);
    cropped.dispose();
    picture.dispose();
    image.dispose();
    codec.dispose();
    if (png == null) {
      throw StateError('Could not load the selected dress reference');
    }
    return png.buffer.asUint8List();
  }
}

DressReference? selectDesignDressReference(Map<String, String> answers) {
  if (answers['Gender / clothing style'] != 'Female' ||
      !['Dress', 'Other outfits', 'Bridal gown', 'Graduation dress']
          .contains(answers['Outfit type'])) return null;
  final bridal = answers['Outfit type'] == 'Bridal gown';
  final candidates = rankedDressReferences(answers)
      .where((r) => bridal ? r.sheet == 'white' : r.sheet != 'white')
      .toList();
  return candidates.isEmpty ? null : candidates.first;
}

// FV | Set dress category rules
String designCategoryInstructions(Map<String, String> answers) {
  final type = answers['Outfit type'] ?? 'outfit';
  final female = answers['Gender / clothing style'] == 'Female';
  final dress = selectDesignDressReference(answers) != null;
  return 'SELECTED CATEGORY: ${female ? 'Womenswear' : 'Menswear'}, $type. '
      '${dress ? 'Create ONE contemporary dress with a continuous skirt matching the supplied dress reference and selected neckline, sleeves, silhouette and length. Other outfits in this dress questionnaire means a contemporary dress variant.' : 'Create only the selected contemporary outfit and its specified pieces.'} '
      'The occasion sets formality, not regional identity. Keep the mannequin head uncovered. '
      'Do not add a cap, turban, dishdasha, tunic-and-trousers set or traditional costume. '
      'Use user-selected fabric and colour; the reference guides garment construction, not wearer identity.';
}

// FV | Rank the closest dress references first
List<DressReference> rankedDressReferences(Map<String, String> answers) {
  if (answers['Gender / clothing style'] != 'Female' ||
      (answers['Age group'] ?? '').startsWith('Child') ||
      (answers['Age group'] ?? '').startsWith('Teen') ||
      answers['Occasion'] == 'Abaya') {
    return [];
  }
  final results = dressReferences.toList();
  results.sort((a, b) {
    final score = b.score(answers).compareTo(a.score(answers));
    return score != 0 ? score : a.id.compareTo(b.id);
  });
  return results;
}

const dressReferences = <DressReference>[
  DressReference(
      "white-01",
      "white",
      "item 1, counted left-to-right then top-to-bottom",
      "White",
      "Long",
      "Mermaid",
      "V-neck",
      "Sleeveless",
      "Satin",
      "Minimal slip",
      [0.145, 0.01, 0.3, 0.46]),
  DressReference(
      "white-02",
      "white",
      "item 2, counted left-to-right then top-to-bottom",
      "White",
      "Short",
      "A-line",
      "Sweetheart",
      "Sleeveless",
      "Lace",
      "Floral lace",
      [0.37, 0.04, 0.595, 0.35]),
  DressReference(
      "white-03",
      "white",
      "item 3, counted left-to-right then top-to-bottom",
      "White",
      "Midi",
      "Sheath",
      "Square",
      "Sleeveless",
      "Satin",
      "Draped waist and slit",
      [0.655, 0.047, 0.84, 0.415]),
  DressReference(
      "white-04",
      "white",
      "item 4, counted left-to-right then top-to-bottom",
      "White",
      "Long",
      "Bodycon",
      "Sweetheart",
      "Sleeveless",
      "Crepe",
      "Minimal",
      [0.155, 0.525, 0.3, 0.968]),
  DressReference(
      "white-05",
      "white",
      "item 5, counted left-to-right then top-to-bottom",
      "White",
      "Long",
      "Sheath",
      "Cowl",
      "Sleeveless",
      "Satin",
      "Draped",
      [0.375, 0.53, 0.54, 0.968]),
  DressReference(
      "white-06",
      "white",
      "item 6, counted left-to-right then top-to-bottom",
      "White",
      "Long",
      "Sheath",
      "Round neck",
      "Sleeveless",
      "Crepe",
      "Minimal side slit",
      [0.62, 0.495, 0.777, 0.966]),
  DressReference(
      "blue-01",
      "blue",
      "item 1, counted left-to-right then top-to-bottom",
      "Blue",
      "Midi",
      "Mermaid",
      "Square",
      "Sleeveless",
      "Crepe",
      "Ruched",
      [0.095, 0, 0.25, 0.323]),
  DressReference(
      "blue-02",
      "blue",
      "item 2, counted left-to-right then top-to-bottom",
      "Blue",
      "Long",
      "A-line",
      "Cowl",
      "Sleeveless",
      "Satin",
      "Side slit",
      [0.282, 0, 0.49, 0.323]),
  DressReference(
      "blue-03",
      "blue",
      "item 3, counted left-to-right then top-to-bottom",
      "Blue",
      "Short",
      "A-line",
      "Sweetheart",
      "Sleeveless",
      "Satin",
      "Tiered ruffles",
      [0.49, 0, 0.727, 0.324]),
  DressReference(
      "blue-04",
      "blue",
      "item 4, counted left-to-right then top-to-bottom",
      "Blue",
      "Short",
      "Bodycon",
      "Square",
      "Sleeveless",
      "Satin",
      "Ruched",
      [0.737, 0.047, 0.915, 0.29]),
  DressReference(
      "blue-05",
      "blue",
      "item 5, counted left-to-right then top-to-bottom",
      "Navy",
      "Short",
      "Bodycon",
      "Cowl",
      "Sleeveless",
      "Crepe",
      "Asymmetric ruching",
      [0.095, 0.333, 0.273, 0.635]),
  DressReference(
      "blue-06",
      "blue",
      "item 6, counted left-to-right then top-to-bottom",
      "Navy",
      "Short",
      "A-line",
      "Cowl",
      "Sleeveless",
      "Satin",
      "Minimal",
      [0.28, 0.332, 0.493, 0.635]),
  DressReference(
      "blue-07",
      "blue",
      "item 7, counted left-to-right then top-to-bottom",
      "Navy",
      "Midi",
      "Sheath",
      "V-neck",
      "Sleeveless",
      "Crepe",
      "Wrap and slit",
      [0.55, 0.333, 0.727, 0.643]),
  DressReference(
      "blue-08",
      "blue",
      "item 8, counted left-to-right then top-to-bottom",
      "Navy",
      "Long",
      "Mermaid",
      "V-neck",
      "Sleeveless",
      "Satin",
      "Minimal",
      [0.757, 0.333, 0.902, 0.638]),
  DressReference(
      "blue-09",
      "blue",
      "item 9, counted left-to-right then top-to-bottom",
      "Blue",
      "Long",
      "Sheath",
      "Cowl",
      "Sleeveless",
      "Satin",
      "Side slit",
      [0.105, 0.655, 0.28, 0.984]),
  DressReference(
      "blue-10",
      "blue",
      "item 10, counted left-to-right then top-to-bottom",
      "Blue",
      "Long",
      "Mermaid",
      "Halter",
      "Sleeveless",
      "Satin",
      "Cross straps and cutout",
      [0.336, 0.65, 0.48, 0.985]),
  DressReference(
      "blue-11",
      "blue",
      "item 11, counted left-to-right then top-to-bottom",
      "Teal",
      "Midi",
      "Bodycon",
      "Square",
      "Sleeveless",
      "Crepe",
      "Ruched",
      [0.528, 0.675, 0.698, 0.984]),
  DressReference(
      "blue-12",
      "blue",
      "item 12, counted left-to-right then top-to-bottom",
      "Blue",
      "Midi",
      "Sheath",
      "Halter",
      "Sleeveless",
      "Satin",
      "Draped asymmetric hem",
      [0.739, 0.67, 0.895, 0.983]),
  DressReference(
      "black-01",
      "black",
      "item 1, counted left-to-right then top-to-bottom",
      "Black",
      "Long",
      "Bodycon",
      "High neck",
      "Sleeveless",
      "Crepe",
      "Minimal",
      [0.14, 0, 0.31, 0.515]),
  DressReference(
      "black-02",
      "black",
      "item 2, counted left-to-right then top-to-bottom",
      "Black",
      "Long",
      "Mermaid",
      "Halter",
      "Sleeveless",
      "Crepe",
      "Minimal",
      [0.317, 0, 0.465, 0.529]),
  DressReference(
      "black-03",
      "black",
      "item 3, counted left-to-right then top-to-bottom",
      "Black",
      "Long",
      "A-line",
      "Sweetheart",
      "Sleeveless",
      "Crepe",
      "High slit",
      [0.46, 0, 0.74, 0.5]),
  DressReference(
      "black-04",
      "black",
      "item 4, counted left-to-right then top-to-bottom",
      "Black",
      "Long",
      "Sheath",
      "Square",
      "Sleeveless",
      "Satin",
      "Minimal",
      [0.69, 0, 0.866, 0.5]),
  DressReference(
      "black-05",
      "black",
      "item 5, counted left-to-right then top-to-bottom",
      "Black",
      "Long",
      "Bodycon",
      "High neck",
      "Long sleeves",
      "Crepe",
      "Minimal",
      [0.112, 0.523, 0.321, 1]),
  DressReference(
      "black-06",
      "black",
      "item 6, counted left-to-right then top-to-bottom",
      "Black",
      "Long",
      "Sheath",
      "Square",
      "Sleeveless",
      "Crepe",
      "Side slit",
      [0.419, 0.521, 0.592, 1]),
  DressReference(
      "black-07",
      "black",
      "item 7, counted left-to-right then top-to-bottom",
      "Black",
      "Long",
      "Bodycon",
      "Off-shoulder",
      "Long sleeves",
      "Crepe",
      "Folded neckline",
      [0.656, 0.52, 0.88, 1]),
  DressReference(
      "green-01",
      "green",
      "top left",
      "Green",
      "Midi",
      "Bodycon",
      "Off-shoulder",
      "Short sleeves",
      "Crepe",
      "Ruched floral detail",
      [0.18, 0.055, 0.365, 0.46]),
  DressReference("green-02", "green", "top right", "Green", "Midi", "Mermaid",
      "Cowl", "Sleeveless", "Satin", "Draped", [0.58, 0.04, 0.815, 0.464]),
  DressReference("green-03", "green", "center", "Green", "Long", "Bodycon",
      "Halter", "Sleeveless", "Crepe", "Minimal", [0.41, 0.223, 0.56, 0.708]),
  DressReference(
      "green-04",
      "green",
      "bottom left",
      "Green",
      "Long",
      "A-line",
      "Sweetheart",
      "Sleeveless",
      "Satin",
      "Corset bodice and slit",
      [0.156, 0.476, 0.397, 0.966]),
  DressReference(
      "green-05",
      "green",
      "bottom right",
      "Green",
      "Long",
      "Sheath",
      "Cowl",
      "Sleeveless",
      "Satin",
      "Ruffled straps",
      [0.582, 0.475, 0.8, 0.965]),
  DressReference(
      "brown-01",
      "brown",
      "item 1, counted left-to-right then top-to-bottom",
      "Brown",
      "Midi",
      "Mermaid",
      "Square",
      "Sleeveless",
      "Crepe",
      "Ruched",
      [0.186, 0, 0.407, 0.499]),
  DressReference(
      "brown-02",
      "brown",
      "item 2, counted left-to-right then top-to-bottom",
      "Brown",
      "Long",
      "Sheath",
      "V-neck",
      "Sleeveless",
      "Satin",
      "Wrap and slit",
      [0.411, 0, 0.58, 0.505]),
  DressReference(
      "brown-03",
      "brown",
      "item 3, counted left-to-right then top-to-bottom",
      "Brown",
      "Midi",
      "A-line",
      "Asymmetric",
      "Sleeveless",
      "Chiffon",
      "One shoulder and asymmetric hem",
      [0.58, 0.012, 0.837, 0.51]),
  DressReference(
      "brown-04",
      "brown",
      "item 4, counted left-to-right then top-to-bottom",
      "Brown",
      "Long",
      "Sheath",
      "Strapless",
      "Sleeveless",
      "Crepe",
      "Cutout and twist",
      [0.169, 0.502, 0.379, 0.989]),
  DressReference(
      "brown-05",
      "brown",
      "item 5, counted left-to-right then top-to-bottom",
      "Brown",
      "Long",
      "Sheath",
      "Round neck",
      "Sleeveless",
      "Satin",
      "Ruched waist",
      [0.365, 0.498, 0.58, 0.996]),
  DressReference(
      "brown-06",
      "brown",
      "item 6, counted left-to-right then top-to-bottom",
      "Brown",
      "Long",
      "A-line",
      "Square",
      "Sleeveless",
      "Satin",
      "Gathered skirt",
      [0.577, 0.49, 0.855, 0.995]),
  DressReference(
      "red-01",
      "red",
      "item 1, counted left-to-right then top-to-bottom",
      "Red",
      "Midi",
      "Mermaid",
      "Halter",
      "Sleeveless",
      "Crepe",
      "Minimal",
      [0.087, 0.025, 0.238, 0.358]),
  DressReference(
      "red-02",
      "red",
      "item 2, counted left-to-right then top-to-bottom",
      "Red",
      "Long",
      "Sheath",
      "Sweetheart",
      "Sleeveless",
      "Satin",
      "Wrap and slit",
      [0.264, 0.015, 0.379, 0.359]),
  DressReference(
      "red-03",
      "red",
      "item 3, counted left-to-right then top-to-bottom",
      "Red",
      "Midi",
      "Bodycon",
      "Off-shoulder",
      "Short sleeves",
      "Crepe",
      "Draped",
      [0.385, 0, 0.568, 0.364]),
  DressReference(
      "red-04",
      "red",
      "item 4, counted left-to-right then top-to-bottom",
      "Red",
      "Long",
      "Mermaid",
      "Asymmetric",
      "Sleeveless",
      "Crepe",
      "One shoulder",
      [0.564, 0, 0.729, 0.367]),
  DressReference(
      "red-05",
      "red",
      "item 5, counted left-to-right then top-to-bottom",
      "Red",
      "Long",
      "Mermaid",
      "Square",
      "Sleeveless",
      "Crepe",
      "Minimal",
      [0.721, 0, 0.852, 0.368]),
  DressReference(
      "red-06",
      "red",
      "item 6, counted left-to-right then top-to-bottom",
      "Red",
      "Midi",
      "Mermaid",
      "Halter",
      "Sleeveless",
      "Crepe",
      "Ruched",
      [0.094, 0.373, 0.273, 0.701]),
  DressReference(
      "red-07",
      "red",
      "item 7, counted left-to-right then top-to-bottom",
      "Red",
      "Midi",
      "Sheath",
      "V-neck",
      "Sleeveless",
      "Lace",
      "Floral lace",
      [0.259, 0.373, 0.368, 0.708]),
  DressReference(
      "red-08",
      "red",
      "item 8, counted left-to-right then top-to-bottom",
      "Red",
      "Midi",
      "Mermaid",
      "Square",
      "Sleeveless",
      "Crepe",
      "Ruched",
      [0.417, 0.375, 0.562, 0.705]),
  DressReference(
      "red-09",
      "red",
      "item 9, counted left-to-right then top-to-bottom",
      "Red",
      "Long",
      "Bodycon",
      "Strapless",
      "Sleeveless",
      "Crepe",
      "Sweetheart bodice",
      [0.596, 0.368, 0.703, 0.701]),
  DressReference(
      "red-10",
      "red",
      "item 10, counted left-to-right then top-to-bottom",
      "Red",
      "Long",
      "A-line",
      "Strapless",
      "Long sleeves",
      "Lace",
      "Corset and detached sleeves",
      [0.716, 0.371, 0.877, 0.703]),
  DressReference(
      "red-11",
      "red",
      "item 11, counted left-to-right then top-to-bottom",
      "Red",
      "Short",
      "Bodycon",
      "V-neck",
      "Sleeveless",
      "Satin",
      "Wrap",
      [0.112, 0.696, 0.311, 0.986]),
  DressReference(
      "red-12",
      "red",
      "item 12, counted left-to-right then top-to-bottom",
      "Red",
      "Short",
      "Bodycon",
      "High neck",
      "Sleeveless",
      "Crepe",
      "Side ruching",
      [0.307, 0.715, 0.447, 0.984]),
  DressReference(
      "red-13",
      "red",
      "item 13, counted left-to-right then top-to-bottom",
      "Red",
      "Short",
      "Bodycon",
      "Off-shoulder",
      "Long sleeves",
      "Crepe",
      "Ruched",
      [0.459, 0.715, 0.665, 0.991]),
  DressReference(
      "red-14",
      "red",
      "item 14, counted left-to-right then top-to-bottom",
      "Red",
      "Short",
      "A-line",
      "Halter",
      "Sleeveless",
      "Satin",
      "Neck scarf",
      [0.711, 0.715, 0.866, 0.991]),
];
