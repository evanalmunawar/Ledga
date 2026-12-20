import 'package:flutter/material.dart';
import '../../widgets/ledga_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

/// Label akun untuk pilihan tautan: Kantong ditampilkan "Dompet • Kantong".
String goalAccountLabel(Account account, List<Account> all) {
  final parentId = account.parentAccountId;
  if (parentId == null) return account.name;
  for (final a in all) {
    if (a.id == parentId) return '${a.name} • ${account.name}';
  }
  return account.name;
}

class GoalFormScreen extends ConsumerStatefulWidget {
  final SavingsGoal? goal;
  const GoalFormScreen({super.key, this.goal});

  @override
  ConsumerState<GoalFormScreen> createState() => _GoalFormScreenState();
}

class _GoalFormScreenState extends ConsumerState<GoalFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.goal?.name);
  late final _target = TextEditingController(
    text: widget.goal == null
        ? ''
        : (widget.goal!.targetAmount == widget.goal!.targetAmount.roundToDouble()
            ? widget.goal!.targetAmount.toStringAsFixed(0)
            : widget.goal!.targetAmount.toString()),
  );
  late final _note = TextEditingController(text: widget.goal?.note);
  late DateTime? _deadline = widget.goal?.deadline;
  late String? _accountId = widget.goal?.accountId;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline ?? now.add(const Duration(days: 180)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _deadline = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await ref.read(goalRepositoryProvider).saveGoal(
          id: widget.goal?.id,
          name: _name.text.trim(),
          targetAmount: double.parse(_target.text.replaceAll(',', '.')),
          deadline: _deadline,
          accountId: _accountId,
          note: _note.text.trim(),
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(accountsStreamProvider).value ?? [];
    // Target dihitung dalam rupiah, jadi hanya akun IDR yang bisa ditautkan.
    final linkable = ref
        .watch(transactableAccountsProvider)
        .where((a) => a.currency == 'IDR')
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.goal == null ? 'Target Baru' : 'Edit Target'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Nama target',
                hintText: 'Mis. Dana darurat, Liburan, Laptop baru',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _target,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Jumlah target',
                prefixText: 'Rp ',
              ),
              validator: (v) {
                final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                return n == null || n <= 0 ? 'Masukkan jumlah yang valid' : null;
              },
            ),
            ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              title: const Text('Tenggat (opsional)'),
              subtitle: Text(_deadline == null
                  ? 'Tidak ditentukan'
                  : DateFormat('d MMMM yyyy', 'id_ID').format(_deadline!)),
              trailing: _deadline == null
                  ? const Icon(Icons.event_outlined)
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _deadline = null),
                    ),
              onTap: _pickDeadline,
            ),
            LedgaSelect<String?>(
              value: linkable.any((a) => a.id == _accountId) ? _accountId : null,
              decoration: const InputDecoration(
                labelText: 'Tautkan ke dompet / Kantong (opsional)',
                helperText: 'Jika ditautkan, progres mengikuti saldo akun itu. '
                    'Jika tidak, kamu mencatat setoran sendiri.',
                helperMaxLines: 3,
              ),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('Tidak ditautkan (catat manual)')),
                for (final a in linkable)
                  DropdownMenuItem<String?>(
                      value: a.id, child: Text(goalAccountLabel(a, all))),
              ],
              onChanged: (v) => setState(() => _accountId = v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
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
