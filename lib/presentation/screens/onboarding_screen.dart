import 'package:flutter/material.dart';

import '../../core/theme/ledga_icons.dart';
import '../widgets/ledga_tile.dart';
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

  Widget _illustration(BuildContext context) {
    if (_step == 0) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(40),
        child: Image.asset('assets/icon/logo_mark.png', width: 128, height: 128),
      );
    }
    return LedgaTile(
      markup: _step == 1 ? LedgaIcons.wallet : LedgaIcons.lock,
      colors: _step == 1 ? TileColors.sun(context) : TileColors.primary(context),
      size: 128,
      radius: 40,
      iconSize: 60,
    );
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['Selamat datang di Ledga', 'Buat dompet pertama', 'Amankan datamu'];
    const texts = [
      'Semua data tersimpan di HP kamu. Tanpa akun, tanpa internet.',
      'Misalnya Kas atau rekening bank, lengkap dengan saldo awalnya.',
      'Pasang PIN dan pengingat backup. Boleh dilewati.',
    ];
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Transform.rotate(
                    key: ValueKey(_step),
                    angle: -0.07,
                    child: _illustration(context),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              Text(titles[_step],
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 12),
              Text(texts[_step],
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5)),
              const SizedBox(height: 24),
              if (_step == 1)
                OutlinedButton(
                    onPressed: () => showAddAccountSheet(context),
                    child: const Text('Tambah dompet')),
              if (_step == 2) ...[
                OutlinedButton(
                    onPressed: () => _open(const AppLockSettingsScreen()),
                    child: const Text('Atur PIN')),
                const SizedBox(height: 8),
                OutlinedButton(
                    onPressed: () => _open(const BackupReminderScreen()),
                    child: const Text('Atur pengingat backup')),
              ],
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _step ? 28 : 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: i == _step
                            ? scheme.primary
                            : scheme.outlineVariant,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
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
