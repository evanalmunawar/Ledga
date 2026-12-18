import 'package:flutter/material.dart';
import '../../widgets/ledga_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_lock_provider.dart';
import 'pin_flow_screen.dart';

class AppLockSettingsScreen extends ConsumerStatefulWidget {
  const AppLockSettingsScreen({super.key});

  @override
  ConsumerState<AppLockSettingsScreen> createState() => _AppLockSettingsScreenState();
}

class _AppLockSettingsScreenState extends ConsumerState<AppLockSettingsScreen> {
  bool _biometricAvailable = false;

  static const _graceOptions = {
    0: 'Langsung',
    60: 'Setelah 1 menit',
    300: 'Setelah 5 menit',
    900: 'Setelah 15 menit',
  };

  @override
  void initState() {
    super.initState();
    ref.read(appLockProvider.notifier).isBiometricAvailable().then((v) {
      if (mounted) setState(() => _biometricAvailable = v);
    });
  }

  Future<bool> _push(PinFlowMode mode, String title) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => PinFlowScreen(mode: mode, title: title)),
    );
    return ok ?? false;
  }

  Future<void> _enable() async {
    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sebelum mengaktifkan'),
        content: const Text(
          'Ledga 100% offline, jadi PIN yang lupa tidak bisa dipulihkan lewat '
          'email atau server. Satu-satunya cara adalah menghapus data aplikasi '
          'lalu memulihkan dari file backup.\n\n'
          'Pastikan kamu sudah punya backup terbaru dan ingat PIN-nya.\n\n'
          'Kunci ini melindungi dari orang yang membuka aplikasi di HP-mu. '
          'File data di perangkat tidak ikut dienkripsi.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Mengerti, lanjut')),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    await _push(PinFlowMode.create, 'Buat PIN');
  }

  Future<void> _changePin() async {
    if (await _push(PinFlowMode.verify, 'Ubah PIN') && mounted) {
      await _push(PinFlowMode.create, 'PIN Baru');
    }
  }

  Future<void> _disable() async {
    if (await _push(PinFlowMode.verify, 'Matikan Kunci') && mounted) {
      await ref.read(appLockProvider.notifier).disable();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kunci aplikasi dimatikan.')),
        );
      }
    }
  }

  Future<void> _toggleBiometric(bool value) async {
    final controller = ref.read(appLockProvider.notifier);
    if (!value) {
      await controller.disableBiometric();
      return;
    }
    final ok = await controller.enableBiometric();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Biometrik tidak bisa diaktifkan. Pastikan sidik jari '
              'atau wajah sudah terdaftar di pengaturan HP.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kunci Aplikasi')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!lock.enabled) ...[
            const Icon(Icons.lock_outline, size: 48),
            const SizedBox(height: 12),
            const Text(
              'Kunci Ledga dengan PIN 6 digit. Setiap kali aplikasi dibuka, '
              'kamu diminta PIN (atau sidik jari jika diaktifkan).',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _enable, child: const Text('Aktifkan kunci PIN')),
          ] else ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.verified_user_outlined),
              title: const Text('Kunci aplikasi aktif'),
              subtitle: const Text('Dilindungi PIN 6 digit'),
            ),
            if (_biometricAvailable)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.fingerprint),
                title: const Text('Buka dengan sidik jari / biometrik'),
                subtitle: const Text('PIN tetap bisa dipakai kapan saja'),
                value: lock.biometricEnabled,
                onChanged: _toggleBiometric,
              ),
            LedgaSelect<int>(
              value: _graceOptions.containsKey(lock.graceSeconds) ? lock.graceSeconds : 60,
              decoration: const InputDecoration(
                labelText: 'Kunci otomatis',
                helperText: 'Waktu aplikasi di background sebelum meminta PIN lagi',
                helperMaxLines: 2,
                border: OutlineInputBorder(),
              ),
              items: [
                for (final e in _graceOptions.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) {
                if (v != null) {
                  ref.read(appLockProvider.notifier).setGraceSeconds(v);
                }
              },
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.password_outlined),
              title: const Text('Ubah PIN'),
              onTap: _changePin,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.lock_clock_outlined),
              title: const Text('Kunci sekarang'),
              onTap: () => ref.read(appLockProvider.notifier).lockNow(),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.lock_open_outlined,
                  color: Theme.of(context).colorScheme.error),
              title: Text('Matikan kunci',
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: _disable,
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Salah PIN 5 kali berturut-turut mengunci sementara (30 detik, lalu '
            'makin lama). Pengaturan kunci tersimpan di perangkat ini dan tidak '
            'ikut backup, jadi data yang dipulihkan di HP lain tidak terkunci.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
