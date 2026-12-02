import 'package:intl/intl.dart';

/// Memformat angka menjadi string mata uang, mis. "Rp1.250.000" atau "$120.50".
class CurrencyFormatter {
  CurrencyFormatter._();

  static String format(double amount, {String currencyCode = 'IDR'}) {
    switch (currencyCode) {
      case 'USD':
        final formatter = NumberFormat.currency(
          locale: 'en_US',
          symbol: '\$',
          decimalDigits: 2,
        );
        return formatter.format(amount);
      case 'IDR':
      default:
        final formatter = NumberFormat.currency(
          locale: 'id_ID',
          symbol: 'Rp',
          decimalDigits: 0,
        );
        return formatter.format(amount);
    }
  }
}
