import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/utils/input_validator.dart';

void main() {
  group('InputValidator', () {
    // --- Username Tests ---
    group('validateUsername', () {
      test('should return null for valid username', () {
        expect(InputValidator.validateUsername('johnDoe123'), null);
      });

      test('should return error message for empty username', () {
        expect(InputValidator.validateUsername(''), 'Username is required');
      });

      test('should return error message for null username', () {
        expect(InputValidator.validateUsername(null), 'Username is required');
      });

      test('should return error message for username with spaces', () {
        expect(
          InputValidator.validateUsername('john doe'),
          'Username must contain only English letters and numbers, with no spaces or special characters.',
        );
      });

      test(
        'should return error message for username with special characters',
        () {
          expect(
            InputValidator.validateUsername('john@doe'),
            'Username must contain only English letters and numbers, with no spaces or special characters.',
          );
        },
      );
    });

    // --- Email Tests ---
    group('validateEmail', () {
      test('should return null for valid email', () {
        expect(InputValidator.validateEmail('test@example.com'), null);
      });

      test('should return error message for empty email', () {
        expect(InputValidator.validateEmail(''), 'Email is required');
      });

      test('should return error message for null email', () {
        expect(InputValidator.validateEmail(null), 'Email is required');
      });

      test('should return error message for invalid email format', () {
        expect(
          InputValidator.validateEmail('testexample.com'),
          'Please enter a valid email address.',
        );
      });

      test('should return error message for email with spaces', () {
        expect(
          InputValidator.validateEmail('test @example.com'),
          'Email cannot contain spaces.',
        );
      });

      test('should return error message for email with spaces inside', () {
        // The regex might catch this first, but let's test the specific space check if regex passes (it shouldn't)
        // But our code checks regex first.
        expect(
          InputValidator.validateEmail('test user@example.com'),
          'Email cannot contain spaces.',
        );
      });

      test('should return error message for non-English characters', () {
        expect(
          InputValidator.validateEmail('tést@example.com'),
          'Email must contain only English characters.',
        );
      });
    });

    // --- Password Tests ---
    group('validatePassword', () {
      test('should return null for valid password', () {
        expect(InputValidator.validatePassword('StrongP@ss1'), null);
      });

      test('should return error message for empty password', () {
        expect(InputValidator.validatePassword(''), 'Password is required');
      });

      test('should return error message for null password', () {
        expect(InputValidator.validatePassword(null), 'Password is required');
      });

      test('should return error message for short password', () {
        expect(
          InputValidator.validatePassword('Pass1'),
          'Password must be at least 6 characters long.',
        );
      });

      test(
        'should return error message for password with non-English characters',
        () {
          expect(
            InputValidator.validatePassword('Passwörd1!'),
            'Password must contain only English characters.',
          );
        },
      );

      test(
        'should return error message for password without uppercase letter',
        () {
          expect(
            InputValidator.validatePassword('password1!'),
            'Password must contain at least one uppercase letter.',
          );
        },
      );

      test('should return error message for password without number', () {
        expect(
          InputValidator.validatePassword('Password!'),
          'Password must contain at least one number.',
        );
      });

      test(
        'should return error message for password without special character',
        () {
          expect(
            InputValidator.validatePassword('ValidPass9'),
            'Password must contain at least one special character.',
          );
        },
      );
    });
    // --- IP Address Tests ---
    group('validateIpAddress', () {
      test('should return null for valid IPv4 address', () {
        expect(InputValidator.validateIpAddress('192.168.1.1'), null);
      });

      test('should return error message for empty IP address', () {
        expect(InputValidator.validateIpAddress(''), 'IP Address is required');
      });

      test('should return error message for null IP address', () {
        expect(
          InputValidator.validateIpAddress(null),
          'IP Address is required',
        );
      });

      test('should return error message for invalid IP address format', () {
        expect(
          InputValidator.validateIpAddress('256.256.256.256'),
          'Enter a valid IPv4 address (e.g. 192.168.1.15)',
        );
      });

      test(
        'should return error message for IP address with non-numeric characters',
        () {
          expect(
            InputValidator.validateIpAddress('192.168.1.abc'),
            'Enter a valid IPv4 address (e.g. 192.168.1.15)',
          );
        },
      );

      test('should return error message for incomplete IP address', () {
        expect(
          InputValidator.validateIpAddress('192.168.1'),
          'Enter a valid IPv4 address (e.g. 192.168.1.15)',
        );
      });
    });

    // --- Port Tests ---
    group('validatePort', () {
      test('should return null for valid port', () {
        expect(InputValidator.validatePort('8080'), null);
      });

      test('should return error message for empty port', () {
        expect(InputValidator.validatePort(''), 'Port is required');
      });

      test('should return error message for null port', () {
        expect(InputValidator.validatePort(null), 'Port is required');
      });

      test('should return error message for non-numeric port', () {
        expect(
          InputValidator.validatePort('abc'),
          'Enter a valid port (1-65535)',
        );
      });

      test('should return error message for port out of range (low)', () {
        expect(
          InputValidator.validatePort('-1'),
          'Enter a valid port (1-65535)',
        );
      });

      test('should return error message for port out of range (high)', () {
        expect(
          InputValidator.validatePort('65536'),
          'Enter a valid port (1-65535)',
        );
      });

      test('should return error message for port 0', () {
        expect(
          InputValidator.validatePort('0'),
          'Enter a valid port (1-65535)',
        );
      });
    });
  });
}
