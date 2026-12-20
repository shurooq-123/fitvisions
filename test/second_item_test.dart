import 'package:fitvisions/services/ai_generation_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Only a standalone top or bottom can offer another photo', () {
    for (final part in [
      'top',
      'bottom',
      'complete',
      'unknown',
      'single',
      'separates',
      ''
    ]) {
      final item = (part: part, category: 'unisex', twoPiece: false);
      expect(needsSecondItem(item), ['top', 'bottom'].contains(part));
    }
    expect(needsSecondItem(null), isFalse);
    expect(needsSecondItem((part: 'top', category: 'female', twoPiece: true)),
        isFalse);
  });
}
