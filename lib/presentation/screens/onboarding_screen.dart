import 'package:flutter/material.dart';

import 'reminders/backup_reminder_screen.dart';
import 'security/app_lock_settings_screen.dart';
import 'wallets/add_account_sheet.dart';

/// Perkenalan tiga langkah, hanya untuk pengguna baru.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;
  const OnboardingScreen({super.key, required this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;

  void _open(Widget screen) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    const titles = ['Selamat datang di Ledga', 'Buat dompet pertama', 'Amankan datamu'];
    const texts = [
      'Semua data tersimpan di HP kamu. Tanpa akun, tanpa internet.',
      'Misalnya Kas atau rekening bank, lengkap dengan saldo awalnya.',
      'Pasang PIN dan pengingat backup. Boleh dilewati.',
    ];
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Text(titles[_step],
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 12),
              Text(texts[_step]),
              const SizedBox(height: 24),
              if (_step == 1)
                OutlinedButton(
                    onPressed: () => showAddAccountSheet(context),
                    child: const Text('Tambah dompet')),
              if (_step == 2) ...[
                OutlinedButton(
                    onPressed: () => _open(const AppLockSettingsScreen()),
                    child: const Text('Atur PIN')),
                OutlinedButton(
                    onPressed: () => _open(const BackupReminderScreen()),
                    child: const Text('Atur pengingat backup')),
              ],
              const Spacer(),
              FilledButton(
                onPressed: () =>
                    _step < 2 ? setState(() => _step++) : widget.onDone(),
                child: Text(_step < 2 ? 'Lanjut' : 'Mulai'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
