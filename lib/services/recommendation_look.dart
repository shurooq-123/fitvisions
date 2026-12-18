import 'dart:convert';

class RecommendationLook {
  const RecommendationLook(this.cut, this.fabric, this.colours);
  final String cut, fabric, colours;
  String get imageInstructions =>
      'Cut: $cut. Fabric and drape: $fabric. Colours: $colours.';

  static List<RecommendationLook> parse(String answer) {
    var text = answer.trim();
    if (text.startsWith('```')) {
      text = text
          .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '');
    }
    try {
      final decoded = jsonDecode(text);
      final items = decoded['looks'];
      // FV | Require three suggested looks
      if (items is! List || items.length != 3) throw const FormatException();
      return items.map((item) {
        String field(String key) {
          final value = item[key];
          if (value is! String || value.trim().isEmpty || value.length > 240) {
            throw const FormatException();
          }
          return value.trim().replaceAll(RegExp(r'\s+'), ' ');
        }

        // FV | Read the cut, fabric and colors
        return RecommendationLook(
            field('cut'), field('fabric'), field('colours'));
      }).toList();
    } catch (_) {
      throw const FormatException(
          'Could not read the styling suggestions. Please retry.');
    }
  }
}
