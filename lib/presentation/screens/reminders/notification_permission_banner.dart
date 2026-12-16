import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/repository_providers.dart';

/// Peringatan + tombol izin jika notifikasi belum diizinkan. Tidak tampil
/// jika izin sudah ada.
class NotificationPermissionBanner extends ConsumerStatefulWidget {
  const NotificationPermissionBanner({super.key});

  @override
  ConsumerState<NotificationPermissionBanner> createState() =>
      _NotificationPermissionBannerState();
}

class _NotificationPermissionBannerState
    extends ConsumerState<NotificationPermissionBanner> {
  bool _allowed = true;
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final ok = await ref.read(notificationServiceProvider).notificationsAllowed();
    if (mounted) setState(() => _allowed = ok);
  }

  Future<void> _request() async {
    final ok = await ref.read(notificationServiceProvider).requestPermission();
    if (mounted) {
      setState(() {
        _allowed = ok;
        _asked = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_allowed) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_off_outlined, color: scheme.onErrorContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Notifikasi belum diizinkan, pengingat tidak akan muncul.',
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                ),
              ],
            ),
            if (_asked) ...[
              const SizedBox(height: 8),
              Text(
                'Jika izin tidak muncul, aktifkan lewat Pengaturan Android > '
                'Aplikasi > Ledga > Notifikasi.',
                style: TextStyle(color: scheme.onErrorContainer, fontSize: 12),
              ),
            ],
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: _request,
              child: const Text('Izinkan notifikasi'),
            ),
          ],
        ),
      ),
    );
  }
}
