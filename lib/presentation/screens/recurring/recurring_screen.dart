import 'package:flutter/material.dart';
import '../../widgets/ledga_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/repositories/recurring_repository.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

const _frequencies = {
  'weekly': 'Mingguan',
  'monthly': 'Bulanan',
  'yearly': 'Tahunan',
};

final _rulesProvider = StreamProvider<List<RecurringRule>>(
  (ref) => ref.watch(recurringRepositoryProvider).watchAll(),
);

class RecurringScreen extends ConsumerWidget {
  const RecurringScreen({super.key});

  void _openForm(BuildContext context, [RecurringRule? rule]) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _RecurringForm(rule: rule)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(_rulesProvider).value ?? [];
    final accounts = ref.watch(accountsStreamProvider).value ?? [];

    return Scaffold(
      appBar: AppBar(title: const Text('Transaksi Berulang')),
      body: rules.isEmpty
          ? const Center(child: Text('Belum ada transaksi berulang.'))
          : ListView(
              children: [
                for (final rule in rules)
                  ListTile(
                    title: Text(rule.note.isNotEmpty
                        ? rule.note
                        : (rule.type == 'income' ? 'Pemasukan' : 'Pengeluaran')),
                    subtitle: Text(
                      '${CurrencyFormatter.format(rule.amount, currencyCode: accounts.any((a) => a.id == rule.accountId && a.currency == 'USD') ? 'USD' : 'IDR')}'
                      ' • ${_frequencies[rule.frequency]}\n'
                      'Berikutnya ${DateFormat('d MMM yyyy', 'id_ID').format(rule.nextDate)}',
                    ),
                    isThreeLine: true,
                    onTap: () => _openForm(context, rule),
                    trailing: Switch(
                      value: rule.isActive,
                      onChanged: (active) {
                        // Saat diaktifkan lagi, periode selama nonaktif dilewati.
                        var next = rule.nextDate;
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        while (active && next.isBefore(today)) {
                          next = nextOccurrence(next, rule.frequency, rule.anchorDay);
                        }
                        ref.read(recurringRepositoryProvider).save(
                            rule.copyWith(isActive: active, nextDate: next));
                      },
                    ),
                  ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _RecurringForm extends ConsumerStatefulWidget {
  final RecurringRule? rule;
  const _RecurringForm({this.rule});

  @override
  ConsumerState<_RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends ConsumerState<_RecurringForm> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
      text: widget.rule?.amount.toString().replaceAll(RegExp(r'\.0$'), ''));
  late final _note = TextEditingController(text: widget.rule?.note);
  late String _type = widget.rule?.type ?? 'expense';
  late String _frequency = widget.rule?.frequency ?? 'monthly';
  late String? _accountId = widget.rule?.accountId;
  late String? _categoryId = widget.rule?.categoryId;
  late DateTime _date = widget.rule?.nextDate ?? DateUtils.dateOnly(DateTime.now());

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final repo = ref.read(recurringRepositoryProvider);
    final old = widget.rule;
    await repo.save(RecurringRule(
      id: old?.id ?? const Uuid().v4(),
      type: _type,
      amount: double.parse(_amount.text.replaceAll(',', '.')),
      accountId: _accountId!,
      categoryId: _categoryId,
      note: _note.text.trim(),
      frequency: _frequency,
      nextDate: _date,
      anchorDay: old != null && old.nextDate == _date ? old.anchorDay : _date.day,
      isActive: old?.isActive ?? true,
    ));
    await repo.runDue(); // jika mulai hari ini, langsung tercatat
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(transactableAccountsProvider);
    final categories = ref
            .watch(_type == 'expense'
                ? expenseCategoriesProvider
                : incomeCategoriesProvider)
            .value ??
        [];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.rule == null ? 'Tambah Jadwal' : 'Edit Jadwal'),
        actions: [
          if (widget.rule != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Hapus jadwal',
              onPressed: () async {
                await ref.read(recurringRepositoryProvider).delete(widget.rule!.id);
                if (mounted) Navigator.of(this.context).pop();
              },
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'expense', label: Text('Pengeluaran')),
                ButtonSegment(value: 'income', label: Text('Pemasukan')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _categoryId = null;
              }),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Jumlah'),
              validator: (v) {
                final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                return n == null || n <= 0 ? 'Masukkan jumlah yang valid' : null;
              },
            ),
            const SizedBox(height: 12),
            LedgaSelect<String>(
              value: accounts.any((a) => a.id == _accountId) ? _accountId : null,
              decoration: const InputDecoration(labelText: 'Akun'),
              items: [
                for (final a in accounts)
                  DropdownMenuItem(value: a.id, child: Text('${a.name} (${a.currency})')),
              ],
              onChanged: (v) => _accountId = v,
              validator: (v) => v == null ? 'Pilih akun' : null,
            ),
            const SizedBox(height: 12),
            LedgaSelect<String>(
              key: ValueKey(_type),
              value: categories.any((c) => c.id == _categoryId) ? _categoryId : null,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: [
                for (final c in categories)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) => _categoryId = v,
            ),
            const SizedBox(height: 12),
            LedgaSelect<String>(
              value: _frequency,
              decoration: const InputDecoration(labelText: 'Frekuensi'),
              items: [
                for (final e in _frequencies.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => _frequency = v!,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Nama / catatan'),
            ),
            ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              title: const Text('Jadwal berikutnya'),
              subtitle: Text(DateFormat('d MMMM yyyy', 'id_ID').format(_date)),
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
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Simpan')),
          ],
        ),
      ),
    );
  }
}
