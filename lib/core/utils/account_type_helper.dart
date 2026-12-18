import 'package:flutter/material.dart';

import '../theme/ledga_icons.dart';

/// Pemetaan tipe akun (disimpan sebagai string di database) ke label dan ikon.
class AccountTypeHelper {
  AccountTypeHelper._();

  static const Map<String, String> labels = {
    'cash': 'Kas / Tunai',
    'bank': 'Rekening Bank',
    'eWallet': 'E-Wallet',
    'creditCard': 'Kartu Kredit',
    'paylater': 'Paylater',
    'other': 'Lainnya',
  };

  static const Map<String, IconData> icons = {
    'cash': Icons.payments_outlined,
    'bank': Icons.account_balance_outlined,
    'eWallet': Icons.account_balance_wallet_outlined,
    'creditCard': Icons.credit_card,
    'paylater': Icons.schedule,
    'other': Icons.widgets_outlined,
  };

  static const Map<String, String> markups = {
    'cash': LedgaIcons.payments,
    'bank': LedgaIcons.bank,
    'eWallet': LedgaIcons.wallet,
    'creditCard': LedgaIcons.card,
    'paylater': LedgaIcons.clock,
    'other': LedgaIcons.category,
  };

  /// Ikon bergaya Ledga untuk tipe akun.
  static String markupFor(String type) => markups[type] ?? LedgaIcons.category;

  static String labelFor(String type) => labels[type] ?? 'Lainnya';

  static IconData iconFor(String type) => icons[type] ?? Icons.widgets_outlined;
}
