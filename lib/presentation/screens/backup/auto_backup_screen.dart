import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/backup/auto_backup.dart';
import '../../providers/app_lock_provider.dart';
import '../../providers/repository_providers.dart';

class AutoBackupScreen extends ConsumerStatefulWidget {
  const AutoBackupScreen({super.key});

  @override
  ConsumerState<AutoBackupScreen> createState() => _AutoBackupScreenState();
}

class _AutoBackupScreenState extends ConsumerState<AutoBackupScreen> {
  final _password = TextEditingController();
  SharedPreferences? _prefs;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _prefs = p);
    });
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _snack(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _pickFolder() async {
    final dir = await ref
        .read(appLockProvider.notifier)
        .runWithoutLock(() => FilePicker.platform.getDirectoryPath());
    if (dir == null) return;
    await _prefs!.setString(AutoBackup.dirKey, dir);
    if (mounted) setState(() {});
  }

  Future<void> _activate() async {
    if (_prefs!.getString(AutoBackup.dirKey) == null ||
        _password.text.length < 6) {
      return _snack('Pilih folder dan isi password minimal 6 karakter.');
    }
    await AutoBackup.secure
        .write(key: AutoBackup.passKey, value: _password.text);
    try {
      await AutoBackup.run(ref.read(backupRepositoryProvider), force: true);
      _snack('Backup otomatis aktif, file pertama sudah dibuat.');
    } catch (_) {
      await AutoBackup.secure.delete(key: AutoBackup.passKey);
      _snack('Folder tidak bisa ditulisi. Pilih folder di Documents atau Download.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    return Scaffold(
      appBar: AppBar(title: const Text('Backup otomatis')),
      body: prefs == null
          ? const SizedBox.shrink()
          : ListView(padding: const EdgeInsets.all(16), children: [
              const Text('Dibuat saat aplikasi dibuka, paling sering sekali '
                  'sehari, 5 file terakhir disimpan. Backup ini hanya bisa '
                  'dibuka dengan password di bawah, jadi jangan sampai lupa.'),
              ListTile(
                title: const Text('Folder tujuan'),
                subtitle: Text(
                    prefs.getString(AutoBackup.dirKey) ?? 'Belum dipilih'),
                trailing: const Icon(Icons.folder_open),
                onTap: _pickFolder,
              ),
              TextField(
                controller: _password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password backup'),
              ),
              SwitchListTile(
                title: const Text('Sertakan media'),
                value: prefs.getBool(AutoBackup.mediaKey) ?? true,
                onChanged: (v) async {
                  await prefs.setBool(AutoBackup.mediaKey, v);
                  setState(() {});
                },
              ),
              FilledButton(onPressed: _activate, child: const Text('Aktifkan')),
              TextButton(
                onPressed: () async {
                  await AutoBackup.secure.delete(key: AutoBackup.passKey);
                  _snack('Backup otomatis dimatikan.');
                },
                child: const Text('Matikan'),
              ),
            ]),
    );
  }
}
