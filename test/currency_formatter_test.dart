import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/core/utils/currency_formatter.dart';

void main() {
  group('CurrencyFormatter', () {
    test('memformat IDR tanpa desimal', () {
      final result = CurrencyFormatter.format(1250000, currencyCode: 'IDR');
      expect(result, contains('Rp'));
      expect(result, isNot(contains('.00')));
    });

    test('memformat USD dengan dua desimal', () {
      final result = CurrencyFormatter.format(120.5, currencyCode: 'USD');
      expect(result, contains('\$'));
      expect(result, contains('120.50'));
    });

    test('default ke IDR jika kode mata uang tidak dikenali', () {
      final result = CurrencyFormatter.format(1000, currencyCode: 'XXX');
      expect(result, contains('Rp'));
    });
  });
}
