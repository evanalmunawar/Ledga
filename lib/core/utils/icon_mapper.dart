import 'package:flutter/material.dart';

/// Memetakan nama ikon (disimpan sebagai string di database) ke [IconData].
///
/// Dipisah dari model data karena [IconData] tidak bisa disimpan langsung
/// ke SQLite; kita simpan nama stringnya saja.
class IconMapper {
  IconMapper._();

  static const Map<String, IconData> _icons = {
    'restaurant': Icons.restaurant,
    'directions_car': Icons.directions_car,
    'shopping_bag': Icons.shopping_bag,
    'receipt_long': Icons.receipt_long,
    'medical_services': Icons.medical_services,
    'movie': Icons.movie,
    'school': Icons.school,
    'category': Icons.category,
    'work': Icons.work,
    'card_giftcard': Icons.card_giftcard,
    'storefront': Icons.storefront,
    'account_balance_wallet': Icons.account_balance_wallet,
    'account_balance': Icons.account_balance,
    'payments': Icons.payments,
    'trending_up': Icons.trending_up,
  };

  static IconData fromName(String name) {
    return _icons[name] ?? Icons.category;
  }

  /// Daftar nama ikon yang tersedia untuk dipilih pengguna (mis. saat
  /// membuat kategori baru).
  static List<String> get availableNames => _icons.keys.toList();
}
