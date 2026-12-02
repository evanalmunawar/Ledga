import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:ledga/core/utils/currency_formatter.dart';

void main() {
  // NumberFormat untuk locale selain default (mis. 'id_ID') membutuhkan
  // data locale dimuat terlebih dahulu. Di dalam aplikasi Flutter yang
  // sesungguhnya ini otomatis terjadi lewat flutter_localizations, tapi
  // di unit test murni perlu diinisialisasi manual.
  setUpAll(() async {
    await initializeDateFormatting();
  });

  group('CurrencyFormatter', () {
    test('memformat IDR tanpa desimal', () {
      final result = CurrencyFormatter.format(1250000, currencyCode: 'IDR');
      expect(result, contains('Rp'));
      // Format IDR tidak memakai desimal, jadi tidak boleh diakhiri
      // dengan ",00" (pemisah desimal ala id_ID).
      expect(result, isNot(endsWith(',00')));
      expect(result, isNot(endsWith('.00')));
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
