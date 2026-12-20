import 'package:flutter/material.dart';

/// Transisi antar layar Ledga: layar baru muncul dengan memudar sambil naik
/// sedikit, sementara layar di bawahnya mengecil tipis untuk memberi kesan
/// kedalaman. Lembut dan cepat, tanpa geser penuh yang terasa kaku.
class LedgaPageTransitionsBuilder extends PageTransitionsBuilder {
  const LedgaPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final enter = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final under = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    // Halaman yang dibuka dari layar lain (form, detail) dibatasi lebarnya di
    // layar lebar supaya kolom dan tombol tidak melebar sampai ke tepi.
    // Layar utama tiap tujuan (route pertama) tetap selebar area konten.
    final constrain = !route.isFirst && MediaQuery.sizeOf(context).width >= 800;
    final page = constrain
        ? Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: child,
            ),
          )
        : child;
    return ScaleTransition(
      scale: Tween<double>(begin: 1, end: 0.97).animate(under),
      child: FadeTransition(
        opacity: enter,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(enter),
          child: page,
        ),
      ),
    );
  }
}

/// Peta transisi untuk semua platform. iOS tetap memakai transisi native
/// (lengkap dengan geser-untuk-kembali).
const PageTransitionsTheme ledgaPageTransitions = PageTransitionsTheme(
  builders: <TargetPlatform, PageTransitionsBuilder>{
    TargetPlatform.android: LedgaPageTransitionsBuilder(),
    TargetPlatform.windows: LedgaPageTransitionsBuilder(),
    TargetPlatform.linux: LedgaPageTransitionsBuilder(),
    TargetPlatform.macOS: LedgaPageTransitionsBuilder(),
    TargetPlatform.fuchsia: LedgaPageTransitionsBuilder(),
    TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
  },
);
