import 'package:flutter/material.dart';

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

  static String labelFor(String type) => labels[type] ?? 'Lainnya';

  static IconData iconFor(String type) => icons[type] ?? Icons.widgets_outlined;
}
