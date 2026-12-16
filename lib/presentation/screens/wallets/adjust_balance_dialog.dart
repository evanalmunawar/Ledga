import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../providers/repository_providers.dart';

/// Menyamakan saldo catatan dengan saldo asli; selisihnya dicatat sebagai
/// pemasukan/pengeluaran tanpa kategori dengan catatan "Penyesuaian saldo".
Future<void> showAdjustBalanceDialog(
  BuildContext context,
  WidgetRef ref,
  Account account,
  double current,
) async {
  final repo = ref.read(transactionRepositoryProvider);
  var input = '';
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Sesuaikan saldo'),
      content: TextField(
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(
            decimal: true, signed: true),
        decoration: InputDecoration(
          labelText: 'Saldo sebenarnya',
          helperText:
              'Tercatat: ${CurrencyFormatter.format(current, currencyCode: account.currency)}',
        ),
        onChanged: (v) => input = v,
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal')),
        TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Simpan')),
      ],
    ),
  );
  if (ok != true) return;
  // IDR: titik = ribuan, koma = desimal. USD sebaliknya.
  final clean = account.currency == 'IDR'
      ? input.trim().replaceAll('.', '').replaceAll(',', '.')
      : input.trim().replaceAll(',', '');
  final actual = double.tryParse(clean);
  if (actual == null) return;
  final diff = actual - current;
  if (diff.abs() < 0.005) return;
  await repo.addTransaction(
    type: diff > 0 ? 'income' : 'expense',
    amount: diff.abs(),
    accountId: account.id,
    note: 'Penyesuaian saldo',
    date: DateTime.now(),
  );
}
