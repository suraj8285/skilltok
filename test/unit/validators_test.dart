import 'package:flutter_test/flutter_test.dart';
import 'package:skilltok/core/utils/validators.dart';

void main() {
  group('Validators Unit Tests', () {
    test('email validator returns error when null or empty', () {
      expect(Validators.email(null), 'Email required');
      expect(Validators.email(''), 'Email required');
    });

    test('email validator returns error when missing @', () {
      expect(Validators.email('invalidemail.com'), 'Invalid email');
    });

    test('email validator returns null for valid email', () {
      expect(Validators.email('test@example.com'), null);
    });

    test('password validator returns error when too short', () {
      expect(Validators.password('12345'), 'Min 6 characters required');
      expect(Validators.password(null), 'Min 6 characters required');
    });

    test('password validator returns null when length is sufficient', () {
      expect(Validators.password('123456'), null);
      expect(Validators.password('securepassword'), null);
    });
  });
}
