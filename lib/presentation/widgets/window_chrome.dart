import 'dart:io';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/ledga_icons.dart';

/// True di Windows, Linux, dan macOS.
bool get isDesktopPlatform =>
    Platform.isWindows || Platform.isLinux || Platform.isMacOS;

/// Menyiapkan jendela desktop tanpa title bar bawaan OS. Tombol minimize,
/// maximize, dan close digantikan [WindowChrome]. Tidak berpengaruh di
/// Android/iOS.
Future<void> setupDesktopWindow() async {
  if (!isDesktopPlatform) return;
  await windowManager.ensureInitialized();
  const options = WindowOptions(
    size: Size(1280, 800),
    minimumSize: Size(900, 600),
    center: true,
    title: 'Ledga',
    titleBarStyle: TitleBarStyle.hidden,
    windowButtonVisibility: false,
  );
  await windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.show();
    await windowManager.focus();
  });
}

/// Pembungkus seluruh aplikasi di desktop: strip tipis tanpa judul yang bisa
/// diseret untuk memindah jendela, dengan tombol jendela bergaya Ledga di
/// kanan atas. Di Android/iOS langsung mengembalikan [child].
class WindowChrome extends StatelessWidget {
  final Widget child;

  const WindowChrome({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!isDesktopPlatform) return child;
    final theme = Theme.of(context);
    return Column(
      children: [
        Material(
          color: theme.scaffoldBackgroundColor,
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                const Expanded(
                  child: DragToMoveArea(child: SizedBox.expand()),
                ),
                const _WindowButtons(),
                const SizedBox(width: 20),
              ],
            ),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

class _WindowButtons extends StatelessWidget {
  const _WindowButtons();

  Future<void> _toggleMaximize() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final l = context.ledga;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: s.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _WinButton(
            tooltip: 'Minimize',
            icon: LedgaIcons.minimize,
            color: s.onSurface,
            onTap: windowManager.minimize,
          ),
          const SizedBox(width: 2),
          _WinButton(
            tooltip: 'Maximize',
            icon: LedgaIcons.maximize,
            color: s.onSurface,
            onTap: _toggleMaximize,
          ),
          const SizedBox(width: 2),
          _WinButton(
            tooltip: 'Tutup',
            icon: LedgaIcons.close,
            color: l.expense,
            background: l.expenseSoft,
            onTap: windowManager.close,
          ),
        ],
      ),
    );
  }
}

class _WinButton extends StatelessWidget {
  final String tooltip;
  final String icon;
  final Color color;
  final Color? background;
  final Future<void> Function() onTap;

  const _WinButton({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onTap,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    // Catatan: sengaja tanpa Tooltip. Strip ini berada di luar Navigator
    // (lewat MaterialApp.builder), jadi tidak punya Overlay; Tooltip akan
    // melempar error saat kursor menyentuhnya dan seluruh strip berubah
    // menjadi kotak abu-abu.
    return Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: background ?? Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          mouseCursor: SystemMouseCursors.click,
          onTap: () => onTap(),
          child: SizedBox(
            width: 38,
            height: 32,
            child: Center(child: LedgaIcon(icon, size: 16, color: color)),
          ),
        ),
      ),
    );
  }
}
