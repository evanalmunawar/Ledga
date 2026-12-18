import 'package:flutter/material.dart';

import '../theme/ledga_icons.dart';

/// Memetakan nama ikon (disimpan sebagai string di database) ke ikon.
///
/// Dipisah dari model data karena [IconData] tidak bisa disimpan langsung
/// ke SQLite; kita simpan nama stringnya saja. Nama-nama lama (gaya
/// Material) dipertahankan supaya data yang sudah ada tetap cocok.
///
/// - [markup] menghasilkan ikon bergaya Ledga (dipakai lewat [LedgaIcon]).
/// - [fromName] tetap tersedia sebagai [IconData] bergaya membulat untuk
///   layar yang belum dipindah.
class IconMapper {
  IconMapper._();

  static const Map<String, IconData> _icons = {
    'restaurant': Icons.restaurant_rounded,
    'directions_car': Icons.directions_car_rounded,
    'shopping_bag': Icons.shopping_bag_rounded,
    'receipt_long': Icons.receipt_long_rounded,
    'medical_services': Icons.medical_services_rounded,
    'movie': Icons.movie_rounded,
    'school': Icons.school_rounded,
    'category': Icons.category_rounded,
    'work': Icons.work_rounded,
    'card_giftcard': Icons.card_giftcard_rounded,
    'storefront': Icons.storefront_rounded,
    'account_balance_wallet': Icons.account_balance_wallet_rounded,
    'account_balance': Icons.account_balance_rounded,
    'payments': Icons.payments_rounded,
    'trending_up': Icons.trending_up_rounded,
  };

  static const Map<String, String> _markup = {
    'restaurant': LedgaIcons.bowl,
    'directions_car': LedgaIcons.car,
    'shopping_bag': LedgaIcons.bag,
    'receipt_long': LedgaIcons.receipt,
    'medical_services': LedgaIcons.medical,
    'movie': LedgaIcons.movie,
    'school': LedgaIcons.school,
    'category': LedgaIcons.category,
    'work': LedgaIcons.work,
    'card_giftcard': LedgaIcons.gift,
    'storefront': LedgaIcons.store,
    'account_balance_wallet': LedgaIcons.wallet,
    'account_balance': LedgaIcons.bank,
    'payments': LedgaIcons.payments,
    'trending_up': LedgaIcons.trend,
  };

  static IconData fromName(String name) {
    return _icons[name] ?? Icons.category_rounded;
  }

  /// Ikon bergaya Ledga untuk [name]; kategori tak dikenal memakai ikon grid.
  static String markup(String name) => _markup[name] ?? LedgaIcons.category;

  /// Daftar nama ikon yang tersedia untuk dipilih pengguna (mis. saat
  /// membuat kategori baru).
  static List<String> get availableNames => _icons.keys.toList();
}
