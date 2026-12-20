import 'package:flutter/material.dart';
import '../../widgets/ledga_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../providers/repository_providers.dart';

class TaxReminderFormScreen extends ConsumerStatefulWidget {
  final TaxReminder? reminder;
  const TaxReminderFormScreen({super.key, this.reminder});

  @override
  ConsumerState<TaxReminderFormScreen> createState() => _TaxReminderFormScreenState();
}

class _TaxReminderFormScreenState extends ConsumerState<TaxReminderFormScreen> {
  static const _beforeOptions = {
    0: 'Tidak ada',
    1: '1 hari sebelumnya',
    3: '3 hari sebelumnya',
    7: '7 hari sebelumnya',
    14: '14 hari sebelumnya',
    30: '30 hari sebelumnya',
  };

  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.reminder?.title);
  late final _note = TextEditingController(text: widget.reminder?.note);
  late DateTime _due = widget.reminder?.dueDate ??
      DateUtils.dateOnly(DateTime.now().add(const Duration(days: 30)));
  late int _daysBefore = widget.reminder?.remindDaysBefore ?? 7;
  late bool _repeat = widget.reminder?.repeatYearly ?? false;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _due = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await ref.read(taxReminderRepositoryProvider).save(
          id: widget.reminder?.id,
          title: _title.text.trim(),
          note: _note.text.trim(),
          dueDate: _due,
          remindDaysBefore: _daysBefore,
          repeatYearly: _repeat,
        );
    // Minta izin notifikasi saat pengingat pertama dibuat.
    await ref.read(notificationServiceProvider).requestPermission();
    await ref.read(reminderCoordinatorProvider).reschedule();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus pengingat?'),
        content: const Text('Pengingat ini dan notifikasinya akan dihapus.'),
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
    if (ok != true) return;
    await ref.read(taxReminderRepositoryProvider).delete(widget.reminder!.id);
    await ref.read(reminderCoordinatorProvider).reschedule();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.reminder == null ? 'Pengingat Baru' : 'Edit Pengingat'),
        actions: [
          if (widget.reminder != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Hapus',
              onPressed: _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: 'Nama pengingat',
                hintText: 'Mis. Pajak motor, PBB rumah, Lapor SPT',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Wajib diisi' : null,
            ),
            ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              title: const Text('Jatuh tempo (hari H)'),
              subtitle: Text(DateFormat('d MMMM yyyy', 'id_ID').format(_due)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: _pickDate,
            ),
            LedgaSelect<int>(
              value: _beforeOptions.containsKey(_daysBefore) ? _daysBefore : 0,
              decoration: const InputDecoration(labelText: 'Ingatkan lebih awal'),
              items: [
                for (final e in _beforeOptions.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _daysBefore = v ?? 0),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ulangi tiap tahun'),
              subtitle: const Text(
                'Saat ditandai selesai, jatuh tempo otomatis maju setahun.',
              ),
              value: _repeat,
              onChanged: (v) => setState(() => _repeat = v),
            ),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            Text(
              'Notifikasi muncul pada hari yang dipilih sebelum jatuh tempo, '
              'lalu pada hari H dan seterusnya diulang setiap 3 jam sampai kamu '
              'menekan Selesai.',
              style: Theme.of(context).textTheme.bodySmall,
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
