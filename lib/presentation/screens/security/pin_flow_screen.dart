import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/lockout.dart';
import '../../providers/app_lock_provider.dart';
import 'pin_pad.dart';

enum PinFlowMode { create, verify }

/// Layar satu-tujuan untuk membuat PIN baru (dua kali ketik) atau
/// memverifikasi PIN lama. Mengembalikan true lewat Navigator.pop jika berhasil.
class PinFlowScreen extends ConsumerStatefulWidget {
  final PinFlowMode mode;
  final String title;

  const PinFlowScreen({super.key, required this.mode, required this.title});

  @override
  ConsumerState<PinFlowScreen> createState() => _PinFlowScreenState();
}

class _PinFlowScreenState extends ConsumerState<PinFlowScreen> {
  String? _firstEntry;

  Future<String?> _submit(String pin) async {
    final controller = ref.read(appLockProvider.notifier);

    if (widget.mode == PinFlowMode.verify) {
      final result = await controller.verifyPin(pin, unlock: false);
      switch (result) {
        case PinResult.ok:
          if (mounted) Navigator.of(context).pop(true);
          return null;
        case PinResult.wrong:
          return 'PIN salah';
        case PinResult.lockedOut:
          return 'Terlalu banyak percobaan salah. Coba lagi nanti.';
      }
    }

    final first = _firstEntry;
    if (first == null) {
      if (isWeakPin(pin)) {
        return 'PIN terlalu mudah ditebak. Hindari angka sama atau berurutan.';
      }
      setState(() => _firstEntry = pin);
      return null;
    }
    if (first != pin) {
      setState(() => _firstEntry = null);
      return 'PIN tidak sama. Ulangi dari awal.';
    }
    await controller.setPin(pin);
    if (mounted) Navigator.of(context).pop(true);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final prompt = widget.mode == PinFlowMode.verify
        ? 'Masukkan PIN saat ini'
        : (_firstEntry == null ? 'Buat PIN 6 digit' : 'Ulangi PIN yang sama');

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(prompt, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 24),
                PinPad(onSubmit: _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
