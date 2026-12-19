import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/save_file.dart';
import '../../../data/backup/backup_repository.dart';
import '../../providers/app_lock_provider.dart';
import '../../providers/finance_providers.dart';
import '../../providers/repository_providers.dart';

/// Menampilkan bottom sheet alur export data: pilih mode (terenkripsi atau
/// tidak), isi password jika perlu, lalu pilih lokasi simpan file.
Future<void> showExportDataSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const _ExportDataSheet(),
  );
}

class _ExportDataSheet extends ConsumerStatefulWidget {
  const _ExportDataSheet();

  @override
  ConsumerState<_ExportDataSheet> createState() => _ExportDataSheetState();
}

class _ExportDataSheetState extends ConsumerState<_ExportDataSheet> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _useEncryption = true;
  bool _obscurePassword = true;
  bool _includeMedia = true;
  bool _isProcessing = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String _defaultFileName() {
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    return 'ledga_backup_$timestamp.$backupFileExtension';
  }

  Future<void> _startExport() async {
    if (_useEncryption && !_formKey.currentState!.validate()) return;

    setState(() => _isProcessing = true);

    try {
      final repo = ref.read(backupRepositoryProvider);
      final BackupExportResult result;

      if (_useEncryption) {
        result = await repo.exportEncrypted(
            password: _passwordController.text, includeMedia: _includeMedia);
      } else {
        result = await repo.exportPlain(includeMedia: _includeMedia);
      }

      // Parameter `bytes` WAJIB disertakan di sini: di Android/iOS,
      // file_picker menulis file langsung dari bytes ini (tidak ada path
      // untuk ditulis manual). Di desktop, file_picker tetap menuliskan
      // bytes yang sama ke path yang dipilih pengguna secara otomatis --
      // jadi tidak perlu lagi menulis file secara manual di kedua kasus.
      // Pemilih file membuat aplikasi sempat di-background; jangan sampai
      // itu memicu kunci aplikasi.
      final savePath = await ref.read(appLockProvider.notifier).runWithoutLock(
            () => FilePicker.platform.saveFile(
              dialogTitle: 'Simpan file backup',
              fileName: _defaultFileName(),
              type: FileType.any,
              bytes: result.fileBytes,
            ),
          );

      await writeIfDesktop(savePath, result.fileBytes);

      if (savePath == null) {
        // Pengguna membatalkan pemilihan lokasi -- tidak ada yang tersimpan.
        if (mounted) setState(() => _isProcessing = false);
        return;
      }

      if (!mounted) return;

      // Catat backup terakhir dan geser jadwal pengingat backup.
      await ref.read(reminderSettingsProvider).markBackupDone();
      ref.invalidate(reminderConfigProvider);
      ref.read(reminderCoordinatorProvider).reschedule();

      if (!mounted) return;

      if (result.isEncrypted) {
        // Recovery code WAJIB ditampilkan sekali di sini -- tidak disimpan
        // di mana pun, jadi ini satu-satunya kesempatan pengguna melihatnya.
        await _showRecoveryCodeDialog(result.recoveryCode!);
      } else {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup berhasil disimpan.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuat backup: $e')),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _showRecoveryCodeDialog(String recoveryCode) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Simpan Kode Pemulihan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kode ini adalah SATU-SATUNYA cara membuka backup ini jika '
              'password lupa. Kode ini tidak disimpan di mana pun dan tidak '
              'bisa ditampilkan ulang setelah ini ditutup.',
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                recoveryCode,
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: recoveryCode));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Kode disalin ke clipboard')),
                  );
                }
              },
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Salin kode'),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop(); // Tutup dialog
              Navigator.of(context).pop(); // Tutup bottom sheet export
            },
            child: const Text('Saya sudah menyimpannya'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Export Data', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 20),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _includeMedia,
                  onChanged: (value) => setState(() => _includeMedia = value),
                  title: const Text('Sertakan media (foto struk)'),
                  subtitle: Text(_includeMedia
                      ? 'Lengkap, tapi ukuran file lebih besar.'
                      : 'File lebih kecil, foto struk tidak ikut dicadangkan.'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _useEncryption,
                  onChanged: (value) => setState(() => _useEncryption = value),
                  title: const Text('Enkripsi file backup'),
                  subtitle: Text(
                    _useEncryption
                        ? 'Aman: file tidak bisa dibaca tanpa password/kode pemulihan.'
                        : 'Tidak aman: siapa pun yang punya filenya bisa membaca isinya.',
                    style: TextStyle(
                      color: _useEncryption
                          ? context.ledga.income
                          : context.ledga.expense,
                    ),
                  ),
                ),

                if (_useEncryption) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () =>
                            setState(() => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.length < 6) {
                        return 'Minimal 6 karakter';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: _obscurePassword,
                    decoration: const InputDecoration(
                      labelText: 'Konfirmasi password',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value != _passwordController.text) {
                        return 'Password tidak sama';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Jika password ini lupa dan kode pemulihan juga hilang, '
                    'data di dalam backup ini TIDAK BISA dipulihkan oleh siapa pun.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                  ),
                ],

                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _isProcessing ? null : _startExport,
                    child: _isProcessing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Pilih Lokasi & Export'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
