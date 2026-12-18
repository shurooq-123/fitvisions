import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/services/account_archive.dart';

void main() {
  test('newest archive comes first and same millisecond retains distinct ids',
      () {
    expect(
        AccountArchive.key('x', 1001).compareTo(AccountArchive.key('y', 1000)),
        lessThan(0));
    expect(AccountArchive.key('x', 1000), isNot(AccountArchive.key('y', 1000)));
  });
  test('archive preserves exact image bytes across chunk boundaries', () {
    for (final size in [1, 700000, 700001, 2100001]) {
      final src = Uint8List.fromList(List.generate(size, (i) => i % 251));
      final parts = AccountArchive.split(src);
      expect(parts.every((p) => p.length <= 700000), isTrue);
      expect(parts.expand((p) => p), orderedEquals(src));
    }
    expect(() => AccountArchive.split(Uint8List(0)), throwsArgumentError);
    expect(() => AccountArchive.split(Uint8List(AccountArchive.maxBytes + 1)),
        throwsArgumentError);
  });
}
