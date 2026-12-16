import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/currency_converter.dart';
import '../../core/utils/reminder_planner.dart';
import 'data_providers.dart';
import 'exchange_rate_provider.dart';
import 'finance_providers.dart';
import 'repository_providers.dart';

/// Keadaan anggaran satu kategori sebelum dan sesudah pengeluaran baru.
class BudgetCheck {
  final String categoryId;
  final String categoryName;
  final double limit;
  final double before;
  final double after;

  const BudgetCheck({
    required this.categoryId,
    required this.categoryName,
    required this.limit,
    required this.before,
    required this.after,
  });

  int get level => budgetAlertLevel(limit: limit, before: before, after: after);
}

/// Dipanggil SEBELUM pengeluaran disimpan: mengambil total terpakai bulan itu
/// saat ini, lalu menambahkan [amount] untuk mendapat nilai sesudahnya.
/// Null jika kategori tidak punya anggaran (anggaran bersifat opsional).
BudgetCheck? captureBudgetCheck(
  WidgetRef ref, {
  required String? categoryId,
  required String accountId,
  required double amount,
  required DateTime date,
}) {
  if (categoryId == null) return null;
  final budgets = ref.read(budgetsStreamProvider).value ?? [];
  final matches = budgets.where((b) => b.categoryId == categoryId);
  if (matches.isEmpty) return null;

  final accounts = ref.read(accountsStreamProvider).value ?? [];
  var currency = 'IDR';
  for (final a in accounts) {
    if (a.id == accountId) currency = a.currency;
  }
  final amountIdr = convertToIdr(
    amount: amount,
    currencyCode: currency,
    usdToIdrRate: ref.read(exchangeRateProvider).rate,
  );

  final spent = ref.read(
          expenseByCategoryProvider(DateTime(date.year, date.month)))[categoryId] ??
      0;

  var name = 'kategori ini';
  final categories = ref.read(expenseCategoriesProvider).value ?? [];
  for (final c in categories) {
    if (c.id == categoryId) name = c.name;
  }

  return BudgetCheck(
    categoryId: categoryId,
    categoryName: name,
    limit: matches.first.amount,
    before: spent,
    after: spent + amountIdr,
  );
}

/// Dipanggil SETELAH pengeluaran tersimpan: menampilkan notifikasi jika
/// peringatan anggaran aktif dan ambang 80%/100% baru saja terlewati.
Future<void> notifyBudgetAlert(WidgetRef ref, BudgetCheck check) async {
  final level = check.level;
  if (level == 0) return;
  final config = await ref.read(reminderSettingsProvider).load();
  if (!config.budgetAlertsEnabled) return;

  final percent = (check.after / check.limit * 100).floor();
  final title = level == 100
      ? 'Anggaran ${check.categoryName} terlampaui'
      : 'Anggaran ${check.categoryName} hampir habis';
  final body = level == 100
      ? 'Pengeluaran ${formatRupiahPlain(check.after)} melewati anggaran '
          '${formatRupiahPlain(check.limit)} bulan ini ($percent%).'
      : 'Sudah terpakai ${formatRupiahPlain(check.after)} dari '
          '${formatRupiahPlain(check.limit)} bulan ini ($percent%).';

  await ref.read(notificationServiceProvider).showNow(
        id: 900000 + (check.categoryId.hashCode & 0xFFFF),
        title: title,
        body: body,
        channel: 'budget',
      );
}
