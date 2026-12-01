import 'package:aangan/core/utils/formatters.dart';
import 'package:aangan/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PkPhone.normalize', () {
    test('accepts common Pakistani formats', () {
      for (final input in [
        '03001234567',
        '3001234567',
        '+923001234567',
        '00923001234567',
        '923001234567',
        '0300-1234567',
        '0300 123 4567',
      ]) {
        expect(PkPhone.normalize(input), '+923001234567', reason: input);
      }
    });

    test('rejects invalid numbers', () {
      for (final input in ['', '0300123', '04212345678', '+14155550123', 'abc', '030012345678']) {
        expect(PkPhone.normalize(input), isNull, reason: input);
      }
    });

    test('display and whatsapp formats', () {
      expect(PkPhone.display('+923001234567'), '+92 300 1234567');
      expect(PkPhone.whatsappDigits('+923001234567'), '923001234567');
    });
  });

  group('Validators', () {
    test('otp', () {
      expect(Validators.otp('123456'), isNull);
      expect(Validators.otp('12345'), 'v_otp');
      expect(Validators.otp('12a456'), 'v_otp');
    });

    test('name', () {
      expect(Validators.name('Ali'), isNull);
      expect(Validators.name(' A '), 'v_name');
      expect(Validators.name('x' * 41), 'v_name');
    });

    test('price', () {
      expect(Validators.price('45,000'), isNull);
      expect(Validators.price('0'), 'v_price');
      expect(Validators.price('abc'), 'v_price');
    });

    test('dimension and optional dimension', () {
      expect(Validators.dimension('6.5'), isNull);
      expect(Validators.dimension('0'), 'v_dimension');
      expect(Validators.optionalDimension(''), isNull);
      expect(Validators.optionalDimension('-1'), 'v_dimension');
    });

    test('quantity', () {
      expect(Validators.quantity('10'), isNull);
      expect(Validators.quantity('0'), 'v_quantity');
    });
  });

  group('Fmt', () {
    test('PKR formatting', () {
      expect(Fmt.pkr(45000), 'Rs 45,000');
      expect(Fmt.pkrCompact(150000), 'Rs 1.5 lakh');
      expect(Fmt.pkrCompact(25000000), 'Rs 2.5 crore');
      expect(Fmt.pkrCompact(9500), 'Rs 9,500');
    });

    test('parsePrice', () {
      expect(Fmt.parsePrice('1,20,000'), 120000);
      expect(Fmt.parsePrice('x'), isNull);
    });

    test('relative time', () {
      final now = DateTime(2026, 1, 10, 12);
      expect(Fmt.relative(now.subtract(const Duration(seconds: 20)), now: now), 'now');
      expect(Fmt.relative(now.subtract(const Duration(minutes: 5)), now: now), '5m');
      expect(Fmt.relative(now.subtract(const Duration(hours: 3)), now: now), '3h');
      expect(Fmt.relative(now.subtract(const Duration(days: 2)), now: now), '2d');
    });
  });
}
