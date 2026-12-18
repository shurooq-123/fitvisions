import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitvisions/services/phone_validation.dart';
import 'package:fitvisions/services/auth_service.dart';
import 'package:fitvisions/services/history_feed.dart';

void main() {
  test('Mobile validation follows selected country and normalizes dialing code',
      () {
    expect(internationalMobile('91234567', 'OM'), '+96891234567');
    expect(internationalMobile('9008798', 'OM'), isNull);
    expect(internationalMobile('912345676', 'OM'), isNull);
    expect(internationalMobile('501234567', 'AE'), '+971501234567');
    expect(internationalMobile('9876543210', 'IN'), '+919876543210');
    expect(internationalMobile('07400123456', 'GB'), '+447400123456');
    expect(internationalMobile('123', 'US'), isNull);
  });
  test('Password requires a number as well as existing complexity', () {
    expect(AuthService.isValidPassword('Password!'), isFalse);
    expect(AuthService.isValidPassword('Password1!'), isTrue);
  });
  test('Only creations and saved recommendations appear newest first', () {
    final result = userResults([
      for (final title in [
        'Signed in',
        'Signed out',
        'Password changed',
        'Subscription selected: Basic',
        'Feedback sent',
        'Payment request submitted (not charged)',
        'Measurements saved / updated',
        'personal image uploaded',
        'تسجيل الدخول'
      ])
        {'title': title},
      {'title': 'Avatar recommendations'},
      {
        'kind': 'avatar',
        'previewBase64': 'saved',
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(20)
      },
      {
        'kind': 'clothes',
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(30)
      },
    ]);
    expect(result.length, 3);
    expect(result.first['kind'], 'clothes');
    expect(result[1]['previewBase64'], 'saved');
    expect(result.last['title'], 'Avatar recommendations');
  });
}
