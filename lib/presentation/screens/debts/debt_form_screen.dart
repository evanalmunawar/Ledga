import 'package:flutter/material.dart';
import '../../widgets/ledga_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/debt_math.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

class DebtFormScreen extends ConsumerStatefulWidget {
  final String initialDirection;
  const DebtFormScreen({super.key, required this.initialDirection});

  @override
  ConsumerState<DebtFormScreen> createState() => _DebtFormScreenState();
}

class _DebtFormScreenState extends ConsumerState<DebtFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _note = TextEditingController();
  final _amount = TextEditingController();
  final _rate = TextEditingController(text: '0');
  final _tenor = TextEditingController();

  late String _direction = widget.initialDirection;
  String _kind = 'personal';
  String _method = 'none';
  DateTime _start = DateUtils.dateOnly(DateTime.now());
  DateTime? _due;
  String? _accountId;
  bool _saving = false;

  bool get _formal => _kind == 'formal';

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    _amount.dispose();
    _rate.dispose();
    _tenor.dispose();
    super.dispose();
  }

  double? get _amountValue =>
      double.tryParse(_amount.text.replaceAll(',', '.'));

  DebtSummary? get _preview {
    final amount = _amountValue;
    final tenor = int.tryParse(_tenor.text);
    if (!_formal || amount == null || amount <= 0 || tenor == null || tenor <= 0) {
      return null;
    }
    return DebtSummary.compute(
      principal: amount,
      method: _method,
      rate: double.tryParse(_rate.text.replaceAll(',', '.')) ?? 0,
      tenor: tenor,
      paid: 0,
    );
  }

  Future<void> _pickDate({required bool due}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: due ? (_due ?? _start) : _start,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => due ? _due = picked : _start = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await ref.read(debtRepositoryProvider).addDebt(
          direction: _direction,
          kind: _kind,
          name: _name.text.trim(),
          note: _note.text.trim(),
          principal: _amountValue!,
          interestMethod: _formal ? _method : 'none',
          interestRate: _formal && _method != 'none'
              ? (double.tryParse(_rate.text.replaceAll(',', '.')) ?? 0)
              : 0,
          tenorMonths: _formal ? int.parse(_tenor.text) : null,
          startDate: _start,
          dueDate: _formal ? null : _due,
          accountId: _accountId,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final mine = _direction == 'owed_by_me';
    // Utang/piutang dicatat dalam rupiah, jadi hanya dompet IDR yang ditawarkan.
    final accounts = ref
        .watch(transactableAccountsProvider)
        .where((a) => a.currency == 'IDR')
        .toList();
    final preview = _preview;

    return Scaffold(
      appBar: AppBar(title: const Text('Catat Utang / Piutang')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'owed_by_me', label: Text('Utang Saya')),
                ButtonSegment(value: 'owed_to_me', label: Text('Piutang')),
              ],
              selected: {_direction},
              onSelectionChanged: (s) => setState(() {
                _direction = s.first;
                // Piutang selalu bersifat pribadi (menalangi teman, keluarga).
                if (_direction == 'owed_to_me') _kind = 'personal';
              }),
            ),
            if (mine) ...[
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                      value: 'personal',
                      icon: Icon(Icons.person_outline),
                      label: Text('Pribadi')),
                  ButtonSegment(
                      value: 'formal',
                      icon: Icon(Icons.account_balance_outlined),
                      label: Text('Bank / Pinjol')),
                ],
                selected: {_kind},
                onSelectionChanged: (s) => setState(() => _kind = s.first),
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              decoration: InputDecoration(
                labelText: _formal
                    ? 'Nama bank / pinjol / lembaga'
                    : (mine ? 'Utang ke siapa' : 'Siapa yang berutang'),
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _formal ? 'Jumlah pinjaman (pokok)' : 'Jumlah',
                prefixText: 'Rp ',
              ),
              validator: (v) {
                final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                return n == null || n <= 0 ? 'Masukkan jumlah yang valid' : null;
              },
            ),
            if (_formal) ...[
              LedgaSelect<String>(
                value: _method,
                decoration: const InputDecoration(labelText: 'Jenis bunga'),
                items: const [
                  DropdownMenuItem(value: 'none', child: Text('Tanpa bunga')),
                  DropdownMenuItem(
                      value: 'flat', child: Text('Bunga flat (dari pokok awal)')),
                  DropdownMenuItem(
                      value: 'annuity', child: Text('Bunga efektif (anuitas)')),
                ],
                onChanged: (v) => setState(() => _method = v!),
              ),
              const SizedBox(height: 12),
              if (_method != 'none')
                TextFormField(
                  controller: _rate,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration:
                      const InputDecoration(labelText: 'Bunga per tahun', suffixText: '%'),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                    return n == null || n < 0 ? 'Masukkan bunga yang valid' : null;
                  },
                ),
                const SizedBox(height: 12),
              TextFormField(
                controller: _tenor,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration:
                    const InputDecoration(labelText: 'Tenor', suffixText: 'bulan'),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return n == null || n <= 0 ? 'Isi tenor dalam bulan' : null;
                },
              ),
              if (preview != null)
                Card(
                  margin: const EdgeInsets.only(top: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Cicilan per bulan: ${CurrencyFormatter.format(preview.installment)}'),
                        Text('Total bunga: ${CurrencyFormatter.format(preview.interestTotal)}'),
                        Text('Total yang dibayar: ${CurrencyFormatter.format(preview.totalPayable)}'),
                      ],
                    ),
                  ),
                ),
            ],
            ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              title: Text(_formal ? 'Tanggal pinjaman cair' : 'Tanggal'),
              subtitle: Text(DateFormat('d MMMM yyyy', 'id_ID').format(_start)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () => _pickDate(due: false),
            ),
            if (!_formal)
              ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: const Text('Batas pelunasan (opsional)'),
                subtitle: Text(_due == null
                    ? 'Tidak ditentukan'
                    : DateFormat('d MMMM yyyy', 'id_ID').format(_due!)),
                trailing: _due == null
                    ? const Icon(Icons.event_outlined)
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _due = null),
                      ),
                onTap: () => _pickDate(due: true),
              ),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  hintText: 'Mis. talangan makan bareng'),
            ),
            const SizedBox(height: 8),
            LedgaSelect<String?>(
              value: accounts.any((a) => a.id == _accountId) ? _accountId : null,
              decoration: InputDecoration(
                labelText: 'Catat ke dompet (opsional)',
                helperText: mine
                    ? 'Uang pinjaman dicatat sebagai pemasukan'
                    : 'Uang yang dipinjamkan dicatat sebagai pengeluaran',
              ),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('Jangan catat ke dompet')),
                for (final a in accounts)
                  DropdownMenuItem<String?>(value: a.id, child: Text(a.name)),
              ],
              onChanged: (v) => setState(() => _accountId = v),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}
