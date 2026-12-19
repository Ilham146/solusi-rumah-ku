import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AiConsentRecordModel parses active customer booking photo consent', () {
    final model = AiConsentRecordModel.fromJson({
      'public_id': 'c-123',
      'actor_role': 'customer',
      'source_type': 'booking_photo',
      'source_public_id': 'p-456',
      'booking_public_id': 'b-789',
      'photo_type': 'problem',
      'consent_version': 'v1',
      'is_granted': true,
      'granted_at': '2026-12-19T10:00:00+00:00',
    });

    expect(model.isGranted, isTrue);
    expect(model.canToggleCustomerPhoto, isTrue);
    expect(model.photoType, 'problem');
    expect(model.consentVersion, 'v1');
  });
}