import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/debt_math.dart';
import '../../data/reminders/reminder_settings.dart';
import 'data_providers.dart';
import 'exchange_rate_provider.dart';
import 'repository_providers.dart';

final budgetsStreamProvider = StreamProvider<List<Budget>>((ref) {
  return ref.watch(budgetRepositoryProvider).watchAll();
});

final debtsStreamProvider = StreamProvider<List<Debt>>((ref) {
  return ref.watch(debtRepositoryProvider).watchDebts();
});

final allDebtPaymentsProvider = StreamProvider<List<DebtPayment>>((ref) {
  return ref.watch(debtRepositoryProvider).watchAllPayments();
});

final debtPaymentsProvider =
    StreamProvider.family<List<DebtPayment>, String>((ref, debtId) {
  return ref.watch(debtRepositoryProvider).watchPayments(debtId);
});

/// ID transaksi dompet yang berasal dari utang/piutang. Dikecualikan dari
/// laporan supaya meminjamkan uang tidak terbaca sebagai "pengeluaran".
final debtTransactionIdsProvider = Provider<Set<String>>((ref) {
  final debts = ref.watch(debtsStreamProvider).value ?? [];
  final payments = ref.watch(allDebtPaymentsProvider).value ?? [];
  return {
    for (final d in debts)
      if (d.transactionId != null) d.transactionId!,
    for (final p in payments)
      if (p.transactionId != null) p.transactionId!,
  };
});

/// Total pengeluaran per kategori (dalam IDR) pada bulan [month]
/// (pakai DateTime(tahun, bulan)). Kunci null = tanpa kategori.
final expenseByCategoryProvider =
    Provider.family<Map<String?, double>, DateTime>((ref, month) {
  final transactions = ref.watch(transactionsStreamProvider).value ?? [];
  final accounts = ref.watch(accountsStreamProvider).value ?? [];
  final rate = ref.watch(exchangeRateProvider).rate;
  final debtTx = ref.watch(debtTransactionIdsProvider);
  final currencies = {for (final a in accounts) a.id: a.currency};

  final result = <String?, double>{};
  for (final tx in transactions) {
    if (tx.type != 'expense' || debtTx.contains(tx.id)) continue;
    if (tx.date.year != month.year || tx.date.month != month.month) continue;
    result[tx.categoryId] = (result[tx.categoryId] ?? 0) +
        convertToIdr(
          amount: tx.amount,
          currencyCode: currencies[tx.accountId] ?? 'IDR',
          usdToIdrRate: rate,
        );
  }
  return result;
});

final taxRemindersStreamProvider = StreamProvider<List<TaxReminder>>((ref) {
  return ref.watch(taxReminderRepositoryProvider).watchAll();
});

/// Pengaturan pengingat; panggil ref.invalidate setelah mengubahnya.
final reminderConfigProvider = FutureProvider<ReminderConfig>((ref) {
  return ref.watch(reminderSettingsProvider).load();
});

final goalsStreamProvider = StreamProvider<List<SavingsGoal>>((ref) {
  return ref.watch(goalRepositoryProvider).watchGoals();
});

final allGoalContributionsProvider = StreamProvider<List<GoalContribution>>((ref) {
  return ref.watch(goalRepositoryProvider).watchAllContributions();
});

final goalContributionsProvider =
    StreamProvider.family<List<GoalContribution>, String>((ref, goalId) {
  return ref.watch(goalRepositoryProvider).watchContributions(goalId);
});

/// Jumlah terkumpul tiap target (goalId -> rupiah). Target yang ditautkan ke
/// dompet/Kantong memakai saldo akun itu; selainnya memakai total setoran.
final goalSavedProvider = Provider<Map<String, double>>((ref) {
  final goals = ref.watch(goalsStreamProvider).value ?? [];
  final contributions = ref.watch(allGoalContributionsProvider).value ?? [];
  final balances = ref.watch(accountBalancesProvider);

  final manual = <String, double>{};
  for (final c in contributions) {
    manual[c.goalId] = (manual[c.goalId] ?? 0) + c.amount;
  }
  return {
    for (final g in goals)
      g.id: g.accountId != null && balances.containsKey(g.accountId)
          ? balances[g.accountId]!
          : (manual[g.id] ?? 0),
  };
});

DebtSummary summaryForDebt(Debt d, double paid) => DebtSummary.compute(
      principal: d.principal,
      method: d.interestMethod,
      rate: d.interestRate,
      tenor: d.tenorMonths,
      paid: paid,
    );

/// Ringkasan anggaran bulan berjalan: total terpakai dibanding total batas,
/// hanya untuk kategori yang diberi anggaran.
class BudgetOverview {
  final double spent;
  final double limit;

  const BudgetOverview(this.spent, this.limit);

  bool get hasBudget => limit > 0;
  double get ratio => limit <= 0 ? 0 : spent / limit;
}

final budgetOverviewProvider = Provider<BudgetOverview>((ref) {
  final budgets = ref.watch(budgetsStreamProvider).value ?? [];
  final now = DateTime.now();
  final spent =
      ref.watch(expenseByCategoryProvider(DateTime(now.year, now.month)));
  var limit = 0.0;
  var used = 0.0;
  for (final b in budgets) {
    limit += b.amount;
    used += spent[b.categoryId] ?? 0;
  }
  return BudgetOverview(used, limit);
});

/// Ringkasan utang/piutang yang belum lunas: jumlah aktif, yang sudah lewat
/// jatuh tempo, dan yang jatuh tempo dalam 7 hari ke depan.
class DebtDueOverview {
  final int active;
  final int overdue;
  final int dueSoon;

  const DebtDueOverview(this.active, this.overdue, this.dueSoon);
}

final debtDueOverviewProvider = Provider<DebtDueOverview>((ref) {
  final debts = ref.watch(debtsStreamProvider).value ?? [];
  final payments = ref.watch(allDebtPaymentsProvider).value ?? [];
  final paidByDebt = <String, double>{};
  for (final p in payments) {
    paidByDebt[p.debtId] = (paidByDebt[p.debtId] ?? 0) + p.amount;
  }
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final soon = today.add(const Duration(days: 7));
  var active = 0;
  var overdue = 0;
  var dueSoon = 0;
  for (final d in debts) {
    final s = summaryForDebt(d, paidByDebt[d.id] ?? 0);
    if (s.isSettled) continue;
    active++;
    final next = d.kind == 'formal' ? s.nextDueDate(d.startDate) : d.dueDate;
    if (next == null) continue;
    final due = DateTime(next.year, next.month, next.day);
    if (due.isBefore(today)) {
      overdue++;
    } else if (!due.isAfter(soon)) {
      dueSoon++;
    }
  }
  return DebtDueOverview(active, overdue, dueSoon);
});
