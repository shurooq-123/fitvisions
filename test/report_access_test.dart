import 'package:fitvisions/screens/reports_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Personal reports stay scoped to the authenticated user', () {
    expect(reportOwner('alice', false, null), 'alice');
    expect(() => reportOwner('alice', false, 'bob'), throwsStateError);
    expect(() => reportOwner(' ', false, null), throwsStateError);
  });
  test('Admins can export one user or a combined report', () {
    expect(reportOwner('admin', true, 'alice'), 'alice');
    expect(reportOwner('admin', true, null), isNull);
  });
}
