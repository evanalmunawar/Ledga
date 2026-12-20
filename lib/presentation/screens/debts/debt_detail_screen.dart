import 'package:flutter/material.dart';
import '../../widgets/ledga_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/debt_math.dart';
import '../../providers/data_providers.dart';
import '../../providers/finance_providers.dart';
import '../../providers/repository_providers.dart';

class DebtDetailScreen extends ConsumerWidget {
  final String debtId;
  const DebtDetailScreen({super.key, required this.debtId});

  Future<bool> _confirm(BuildContext context, String title, String body) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Hapus')),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matches =
        (ref.watch(debtsStreamProvider).value ?? []).where((d) => d.id == debtId);
    if (matches.isEmpty) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final debt = matches.first;
    final payments = ref.watch(debtPaymentsProvider(debtId)).value ?? [];
    final paid = payments.fold<double>(0, (sum, p) => sum + p.amount);
    final s = summaryForDebt(debt, paid);
    final mine = debt.direction == 'owed_by_me';
    final color = mine ? context.ledga.expense : context.ledga.income;
    final fmt = DateFormat('d MMM yyyy', 'id_ID');
    final today = DateUtils.dateOnly(DateTime.now());
    final next = debt.kind == 'formal' ? s.nextDueDate(debt.startDate) : debt.dueDate;
    final overdue = !s.isSettled && next != null && next.isBefore(today);

    Widget row(String label, String value, {Color? valueColor}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label),
              Flexible(
                child: Text(value,
                    textAlign: TextAlign.end,
                    style: TextStyle(color: valueColor, fontWeight: FontWeight.w500)),
              ),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(debt.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Hapus',
            onPressed: () async {
              final ok = await _confirm(
                context,
                'Hapus catatan ini?',
                'Catatan, seluruh pembayarannya, dan transaksi dompet yang '
                    'terkait ikut dihapus. Tidak bisa dikembalikan.',
              );
              if (!ok) return;
              await ref.read(debtRepositoryProvider).deleteDebt(debt);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.isSettled ? 'Lunas' : (mine ? 'Sisa utang' : 'Belum dibayar ke saya'),
                    style: TextStyle(color: color, fontSize: 12)),
                Text(
                  CurrencyFormatter.format(s.isSettled ? s.totalPayable : s.remaining),
                  style: TextStyle(
                      color: color, fontSize: 26, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                    value: s.progress, color: color, minHeight: 8,
                    borderRadius: BorderRadius.circular(4)),
                const SizedBox(height: 6),
                Text(
                    'Terbayar ${CurrencyFormatter.format(s.paid)} dari ${CurrencyFormatter.format(s.totalPayable)}',
                    style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          row('Jenis', debt.kind == 'formal' ? 'Bank / pinjol' : 'Pribadi'),
          row('Pokok', CurrencyFormatter.format(s.principal)),
          if (debt.kind == 'formal') ...[
            if (debt.interestMethod != 'none')
              row('Bunga',
                  '${debt.interestRate.toString().replaceAll(RegExp(r'\.0$'), '')}% / tahun '
                  '(${debt.interestMethod == 'flat' ? 'flat' : 'efektif'})'),
            row('Total bunga', CurrencyFormatter.format(s.interestTotal)),
            row('Cicilan per bulan', CurrencyFormatter.format(s.installment)),
            row('Tenor', '${s.paidInstallments} dari ${s.tenor} bulan'),
          ],
          row('Tanggal', fmt.format(debt.startDate)),
          if (next != null)
            row(debt.kind == 'formal' ? 'Jatuh tempo berikutnya' : 'Batas pelunasan',
                '${fmt.format(next)}${overdue ? ' (lewat)' : ''}',
                valueColor: overdue ? context.ledga.expense : null),
          if (debt.note.isNotEmpty) row('Catatan', debt.note),
          const SizedBox(height: 16),
          if (!s.isSettled)
            FilledButton.icon(
              icon: const Icon(Icons.add),
              label: Text(mine ? 'Catat Pembayaran' : 'Catat Pembayaran Diterima'),
              onPressed: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => _PaymentSheet(debt: debt, summary: s),
              ),
            ),
          const SizedBox(height: 16),
          Text('Riwayat pembayaran', style: Theme.of(context).textTheme.titleSmall),
          if (payments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('Belum ada pembayaran.'),
            ),
          for (final p in payments)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(CurrencyFormatter.format(p.amount)),
              subtitle: Text(
                  '${fmt.format(p.date)}${p.note.isEmpty ? '' : ' • ${p.note}'}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final ok = await _confirm(
                    context,
                    'Hapus pembayaran?',
                    'Transaksi dompet yang terkait (jika ada) ikut dihapus.',
                  );
                  if (ok) await ref.read(debtRepositoryProvider).deletePayment(p);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _PaymentSheet extends ConsumerStatefulWidget {
  final Debt debt;
  final DebtSummary summary;
  const _PaymentSheet({required this.debt, required this.summary});

  @override
  ConsumerState<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<_PaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  final _note = TextEditingController();
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  String? _accountId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = widget.summary;
    // Terisi otomatis: cicilan bulanan (maksimal sisa), atau seluruh sisa.
    final suggested = s.tenor != null
        ? (s.installment < s.remaining ? s.installment : s.remaining)
        : s.remaining;
    _amount = TextEditingController(text: suggested.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await ref.read(debtRepositoryProvider).addPayment(
          debt: widget.debt,
          amount: double.parse(_amount.text.replaceAll(',', '.')),
          date: _date,
          note: _note.text.trim(),
          accountId: _accountId,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final mine = widget.debt.direction == 'owed_by_me';
    final accounts = ref
        .watch(transactableAccountsProvider)
        .where((a) => a.currency == 'IDR')
        .toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Jumlah dibayar', prefixText: 'Rp '),
                validator: (v) {
                  final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                  return n == null || n <= 0 ? 'Masukkan jumlah yang valid' : null;
                },
              ),
              ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: Text(DateFormat('d MMMM yyyy', 'id_ID').format(_date)),
                trailing: const Icon(Icons.calendar_today_outlined),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
              ),
              TextFormField(
                controller: _note,
                decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
              ),
              const SizedBox(height: 12),
              LedgaSelect<String?>(
                value: accounts.any((a) => a.id == _accountId) ? _accountId : null,
                decoration: InputDecoration(
                  labelText: 'Catat ke dompet (opsional)',
                  helperText: mine
                      ? 'Dicatat sebagai pengeluaran'
                      : 'Dicatat sebagai pemasukan',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                      value: null, child: Text('Jangan catat ke dompet')),
                  for (final a in accounts)
                    DropdownMenuItem<String?>(value: a.id, child: Text(a.name)),
                ],
                onChanged: (v) => setState(() => _accountId = v),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: const Text('Simpan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
