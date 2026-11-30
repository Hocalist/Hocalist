import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/seller/offer_pitch.dart';

void main() {
  test('blocks common full phone-number formats', () {
    for (final pitch in [
      'Call 3055550123',
      'Try (305) 555-0123',
      'My number is +1 305 555 0123',
      'Call +44 20 7946 0958',
      r'$50. Call 305-555-0123 after 2.',
    ]) {
      expect(offerPitchContainsPhone(pitch), isTrue, reason: pitch);
    }
  });

  test('allows prices, times and ordinary short numbers', () {
    for (final pitch in [
      r'I can do it for $50 or $125.99.',
      'I have 3 left and can meet at 10:30.',
      'Model 2200 with a 65 inch screen',
    ]) {
      expect(offerPitchContainsPhone(pitch), isFalse, reason: pitch);
    }
  });
}
