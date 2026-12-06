import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitvisions/services/recommendation_look.dart';

void main() {
  test('Each caption and image instruction retains its own cut and fabric', () {
    final data = jsonEncode({
      'looks': [
        for (var i = 0; i < 3; i++)
          {'cut': 'Cut $i', 'fabric': 'Fabric $i', 'colours': 'Blue $i'}
      ]
    });
    final looks = RecommendationLook.parse('```json\n$data\n```');
    expect(looks[1].imageInstructions, contains('Fabric 1'));
    expect(looks[1].imageInstructions, isNot(contains('Fabric 0')));
  });
  test('Malformed or incomplete suggestions cannot produce mismatched images',
      () {
    for (final text in [
      'Plain advice',
      '{"looks":[]}',
      '{"looks":[{}, {}, {}]}'
    ]) {
      expect(() => RecommendationLook.parse(text), throwsFormatException);
    }
  });
}
