import 'dart:math';

import '../../widgets/detail_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/currency_converter.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/debt_math.dart';
import '../../../data/backup/card_info_store.dart';
import '../../../data/repositories/recurring_repository.dart';
import '../../providers/data_providers.dart';
import '../../providers/exchange_rate_provider.dart';
import '../../providers/finance_providers.dart';
import '../../providers/repository_providers.dart';

final _rulesProvider = StreamProvider<List<RecurringRule>>(
    (ref) => ref.watch(recurringRepositoryProvider).watchAll());

/// Tagihan kartu kredit/paylater dan perkiraan sisa uang akhir bulan.
class CashFlowScreen extends ConsumerStatefulWidget {
  const CashFlowScreen({super.key});

  @override
  ConsumerState<CashFlowScreen> createState() => _CashFlowScreenState();
}

class _CashFlowScreenState extends ConsumerState<CashFlowScreen> {
  Map<String, dynamic> _info = {};

  @override
  void initState() {
    super.initState();
    CardInfoStore.load().then((v) {
      if (mounted) setState(() => _info = v);
    });
  }

  Future<void> _edit(Account a) async {
    var limit = '${_info[a.id]?['limit'] ?? ''}';
    var due = '${_info[a.id]?['due'] ?? ''}';
    Widget field(String label, String value, ValueChanged<String> onChanged) =>
        TextFormField(
          initialValue: value,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: label),
          onChanged: onChanged,
        );
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(a.name),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          field('Limit', limit, (v) => limit = v),
          field('Tanggal jatuh tempo (1-31)', due, (v) => due = v),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final day = int.tryParse(due);
    setState(() => _info[a.id] = {
          'limit': int.tryParse(limit.replaceAll(RegExp(r'[^0-9]'), '')),
          'due': day == null ? null : day.clamp(1, 31),
        });
    await CardInfoStore.save(_info);
    ref.read(reminderCoordinatorProvider).reschedule();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsStreamProvider).value ?? [];
    final balances = ref.watch(accountBalancesProvider);
    final rate = ref.watch(exchangeRateProvider).rate;
    double idr(double amount, String currency) => convertToIdr(
        amount: amount, currencyCode: currency, usdToIdrRate: rate);

    bool isCard(Account a) => a.type == 'creditCard' || a.type == 'paylater';
    // Kantong mengikuti tipe induknya.
    final cardIds = {
      for (final a in accounts)
        if (isCard(a)) a.id,
    };
    bool onCard(Account a) =>
        cardIds.contains(a.id) || cardIds.contains(a.parentAccountId);

    var cash = 0.0;
    var bills = 0.0;
    for (final a in accounts.where((a) => !a.usesPockets)) {
      final v = idr(balances[a.id] ?? a.initialBalance, a.currency);
      if (onCard(a)) {
        bills += max(0, -v);
      } else {
        cash += v;
      }
    }

    final now = DateTime.now();
    final end = DateTime(now.year, now.month + 1, 0, 23, 59);
    final byId = {for (final a in accounts) a.id: a};
    var income = 0.0;
    var expense = 0.0;
    for (final r in ref.watch(_rulesProvider).value ?? <RecurringRule>[]) {
      final a = byId[r.accountId];
      if (!r.isActive || a == null || onCard(a)) continue;
      var d = r.nextDate;
      while (!d.isAfter(end)) {
        if (r.type == 'income') {
          income += idr(r.amount, a.currency);
        } else {
          expense += idr(r.amount, a.currency);
        }
        d = nextOccurrence(d, r.frequency, r.anchorDay);
      }
    }

    // Cicilan pinjaman formal yang belum dibayar bulan ini.
    final payments = ref.watch(allDebtPaymentsProvider).value ?? [];
    var installments = 0.0;
    for (final d in ref.watch(debtsStreamProvider).value ?? <Debt>[]) {
      if (d.kind != 'formal' || d.direction == 'owed_to_me') continue;
      if (d.startDate.year == now.year && d.startDate.month == now.month) {
        continue;
      }
      var total = 0.0;
      var thisMonth = 0.0;
      for (final p in payments.where((p) => p.debtId == d.id)) {
        total += p.amount;
        if (p.date.year == now.year && p.date.month == now.month) {
          thisMonth += p.amount;
        }
      }
      final due = calcInstallment(
          principal: d.principal,
          method: d.interestMethod,
          annualRate: d.interestRate,
          tenor: d.tenorMonths);
      // Batasi ke sisa kewajiban (cicilan x tenor) agar pinjaman lunas
      // tidak terus dihitung.
      final left = due * (d.tenorMonths ?? 1) - total;
      installments += max(0, min(due - thisMonth, left));
    }

    final result = cash + income - expense - installments - bills;
    Widget row(String label, double value) => InfoRow(
          label: label,
          value: CurrencyFormatter.format(value, currencyCode: 'IDR'),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Tagihan & arus kas')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DetailHeroCard(
            color: DetailHeroCard.colorForType(
                context, result >= 0 ? 'income' : 'expense'),
            label: 'Perkiraan sisa uang di akhir bulan',
            value: CurrencyFormatter.format(result, currencyCode: 'IDR'),
          ),
          const SizedBox(height: 16),
          InfoPanel(children: [
            row('Uang saat ini', cash),
            row('+ Pemasukan berulang', income),
            row('− Pengeluaran berulang', expense),
            row('− Cicilan belum dibayar', installments),
            row('− Tagihan kartu/paylater', bills),
          ]),
          const DetailSectionTitle('Kartu kredit & paylater'),
          if (cardIds.isEmpty)
            const Text('Tambahkan dompet bertipe Kartu Kredit atau Paylater.'),
          for (final a in accounts.where((a) => onCard(a) && !a.usesPockets))
            Builder(builder: (context) {
              final used = max(0.0, -(balances[a.id] ?? a.initialBalance));
              String money(double v) =>
                  CurrencyFormatter.format(v, currencyCode: a.currency);
              final limit = _info[a.id]?['limit'] as num?;
              final due = _info[a.id]?['due'] as int?;
              return Card(
                child: ListTile(
                  title: Text(a.name),
                  subtitle: Text([
                    'Tagihan ${money(used)}',
                    if (limit != null) 'Sisa limit ${money(limit - used)}',
                    if (due != null) 'Jatuh tempo tiap tanggal $due',
                  ].join('\n')),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _edit(a),
                ),
              );
            }),
        ],
      ),
    );
  }
}
