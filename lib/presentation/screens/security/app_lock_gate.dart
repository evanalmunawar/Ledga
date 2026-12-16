import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_lock_provider.dart';
import 'lock_screen.dart';

/// Membungkus seluruh aplikasi (dipasang lewat MaterialApp.builder): menaruh
/// layar kunci di atas semuanya saat terkunci, dan menutup tampilan saat
/// aplikasi di-background agar isi tidak terlihat di daftar aplikasi terbaru.
class AppLockGate extends ConsumerStatefulWidget {
  final Widget child;
  const AppLockGate({super.key, required this.child});

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = ref.read(appLockProvider.notifier);
    switch (state) {
      case AppLifecycleState.inactive:
        controller.onInactive();
      case AppLifecycleState.paused:
        controller.onPaused();
      case AppLifecycleState.resumed:
        controller.onResumed();
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);

    // Selama pengaturan kunci belum terbaca, isi aplikasi jangan sempat tampil.
    if (!lock.loaded) {
      return ColoredBox(color: Theme.of(context).colorScheme.surface);
    }

    final showLock = lock.enabled && lock.locked;
    final showCover = lock.enabled && !lock.locked && lock.covered;

    return Stack(
      children: [
        ExcludeSemantics(excluding: showLock, child: widget.child),
        if (showLock) const Positioned.fill(child: LockScreen()),
        if (showCover)
          Positioned.fill(
            child: ColoredBox(
              color: Theme.of(context).colorScheme.surface,
              child: Center(
                child: Icon(
                  Icons.lock_outline,
                  size: 48,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
