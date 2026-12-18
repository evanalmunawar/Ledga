import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_lock_provider.dart';
import 'pin_pad.dart';

/// Layar kunci yang menutupi seluruh aplikasi saat terkunci.
/// Tidak memakai Navigator/dialog karena berada di atas Navigator aplikasi.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  Timer? _ticker;
  bool _showForgot = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _biometric());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _biometric() async {
    if (!mounted) return;
    if (ref.read(appLockProvider).biometricEnabled) {
      await ref.read(appLockProvider.notifier).unlockWithBiometric();
    }
  }

  Future<String?> _submit(String pin) async {
    final result = await ref.read(appLockProvider.notifier).verifyPin(pin);
    switch (result) {
      case PinResult.ok:
        return null;
      case PinResult.wrong:
        return 'PIN salah';
      case PinResult.lockedOut:
        return 'Terlalu banyak percobaan salah.';
    }
  }

  String? _lockoutMessage(AppLockState lock) {
    final until = lock.lockedUntil;
    if (until == null) return null;
    final remaining = until.difference(DateTime.now());
    if (remaining.inSeconds <= 0) return null;
    final minutes = remaining.inMinutes;
    final seconds = remaining.inSeconds % 60;
    final text = minutes > 0 ? '$minutes menit $seconds detik' : '${remaining.inSeconds} detik';
    return 'Terlalu banyak percobaan. Coba lagi dalam $text.';
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.rotate(
                  angle: -0.07,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.asset('assets/icon/logo_mark.png',
                        width: 84, height: 84),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Ledga terkunci',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                const Text('Masukkan PIN untuk melanjutkan'),
                const SizedBox(height: 24),
                PinPad(
                  onSubmit: _submit,
                  disabledMessage: _lockoutMessage(lock),
                  // Ketuk ikon sidik jari untuk mencoba biometrik lagi.
                  bottomLeft: lock.biometricEnabled
                      ? IconButton(
                          iconSize: 32,
                          color: scheme.primary,
                          tooltip: 'Gunakan sidik jari / biometrik',
                          onPressed: _biometric,
                          icon: const Icon(Icons.fingerprint),
                        )
                      : null,
                ),
                TextButton(
                  onPressed: () => setState(() => _showForgot = !_showForgot),
                  child: const Text('Lupa PIN?'),
                ),
                if (_showForgot)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'Ledga 100% offline, jadi PIN tidak bisa dipulihkan lewat '
                      'email atau server. Satu-satunya cara: hapus data aplikasi '
                      'lewat Pengaturan Android (atau instal ulang), lalu pulihkan '
                      'data dari file backup yang sudah kamu simpan.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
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
