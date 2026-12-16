import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/backup/backup_serializer.dart';
import '../../providers/app_lock_provider.dart';
import '../../providers/repository_providers.dart';

/// Menampilkan bottom sheet alur import data: pilih file, deteksi apakah
/// terenkripsi, minta password/recovery code jika perlu, konfirmasi bahwa
/// ini akan MENGGANTI SELURUH data yang ada saat ini.
Future<void> showImportDataSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const _ImportDataSheet(),
  );
}

enum _UnlockMethod { password, recoveryCode }

class _ImportDataSheet extends ConsumerStatefulWidget {
  const _ImportDataSheet();

  @override
  ConsumerState<_ImportDataSheet> createState() => _ImportDataSheetState();
}

class _ImportDataSheetState extends ConsumerState<_ImportDataSheet> {
  final _secretController = TextEditingController();
  bool _obscureSecret = true;
  bool _isProcessing = false;

  String? _selectedFilePath;
  bool? _isEncrypted;
  _UnlockMethod _unlockMethod = _UnlockMethod.password;
  String? _errorMessage;

  @override
  void dispose() {
    _secretController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final result = await ref.read(appLockProvider.notifier).runWithoutLock(
          () => FilePicker.platform.pickFiles(
            dialogTitle: 'Pilih file backup Ledga',
            type: FileType.any,
          ),
        );
    if (result == null || result.files.single.path == null) return;

    final path = result.files.single.path!;
    setState(() {
      _selectedFilePath = path;
      _errorMessage = null;
      _isEncrypted = null;
    });

    try {
      final repo = ref.read(backupRepositoryProvider);
      final encrypted = await repo.isEncryptedBackup(path);
      setState(() => _isEncrypted = encrypted);
    } on BackupFormatException catch (e) {
      setState(() {
        _errorMessage = e.message;
        _selectedFilePath = null;
      });
    }
  }

  Future<bool> _confirmReplace() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ganti semua data?'),
        content: const Text(
          'SELURUH data Ledga saat ini (dompet, transaksi, kategori, data '
          'investasi) akan DIHAPUS dan diganti dengan isi file backup ini. '
          'Tindakan ini tidak bisa dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ya, Ganti Semua Data'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _startImport() async {
    if (_selectedFilePath == null || _isEncrypted == null) return;

    if (_isEncrypted! && _secretController.text.trim().isEmpty) {
      setState(() => _errorMessage = 'Masukkan password atau kode pemulihan.');
      return;
    }

    final confirmed = await _confirmReplace();
    if (!confirmed) return;

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final repo = ref.read(backupRepositoryProvider);

      if (!_isEncrypted!) {
        await repo.importPlain(_selectedFilePath!);
      } else if (_unlockMethod == _UnlockMethod.password) {
        await repo.importEncryptedWithPassword(
          sourcePath: _selectedFilePath!,
          password: _secretController.text,
        );
      } else {
        await repo.importEncryptedWithRecoveryCode(
          sourcePath: _selectedFilePath!,
          recoveryCode: _secretController.text,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data berhasil dipulihkan.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
              Text('Import Data', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 20),

              OutlinedButton.icon(
                onPressed: _pickFile,
                icon: const Icon(Icons.folder_open_outlined),
                label: Text(
                  _selectedFilePath == null
                      ? 'Pilih File Backup'
                      : _selectedFilePath!.split('/').last,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              if (_isEncrypted == true) ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Icon(Icons.lock_outline, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Text(
                      'File ini terenkripsi',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: AppColors.primary,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SegmentedButton<_UnlockMethod>(
                  segments: const [
                    ButtonSegment(value: _UnlockMethod.password, label: Text('Password')),
                    ButtonSegment(
                      value: _UnlockMethod.recoveryCode,
                      label: Text('Kode Pemulihan'),
                    ),
                  ],
                  selected: {_unlockMethod},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _unlockMethod = selection.first;
                      _secretController.clear();
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _secretController,
                  obscureText: _unlockMethod == _UnlockMethod.password && _obscureSecret,
                  decoration: InputDecoration(
                    labelText: _unlockMethod == _UnlockMethod.password
                        ? 'Password'
                        : 'Kode Pemulihan',
                    border: const OutlineInputBorder(),
                    suffixIcon: _unlockMethod == _UnlockMethod.password
                        ? IconButton(
                            icon: Icon(_obscureSecret
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                            onPressed: () =>
                                setState(() => _obscureSecret = !_obscureSecret),
                          )
                        : null,
                  ),
                ),
              ] else if (_isEncrypted == false) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        size: 18, color: Theme.of(context).colorScheme.outline),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'File ini tidak terenkripsi, bisa langsung diimpor.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],

              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorMessage!,
                  style: const TextStyle(color: AppColors.expense),
                ),
              ],

              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
                  onPressed: (_selectedFilePath == null || _isProcessing)
                      ? null
                      : _startImport,
                  child: _isProcessing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Import & Ganti Semua Data'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
