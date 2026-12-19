import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';

/// Menampilkan splash animasi singkat di atas [child] saat aplikasi dibuka,
/// lalu memudar. [child] sudah dibangun di belakangnya, jadi inisialisasi
/// data berjalan selama splash tampil dan tidak ada jeda tambahan.
class SplashGate extends StatefulWidget {
  final Widget child;
  final Duration duration;

  const SplashGate({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1100),
  });

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool _fading = false;
  bool _removed = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.duration, () {
      if (mounted) setState(() => _fading = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Posisi pertama selalu [child] agar state-nya tidak hilang saat
        // splash dilepas.
        Positioned.fill(child: widget.child),
        if (!_removed)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: _fading,
              child: AnimatedOpacity(
                opacity: _fading ? 0 : 1,
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOut,
                onEnd: () {
                  if (_fading && mounted) setState(() => _removed = true);
                },
                child: const _SplashView(),
              ),
            ),
          ),
      ],
    );
  }
}

class _SplashView extends StatefulWidget {
  const _SplashView();

  @override
  State<_SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<_SplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Hormati pengaturan "kurangi animasi" milik sistem.
    if (MediaQuery.of(context).disableAnimations) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Animation<double> _iv(double a, double b, [Curve curve = Curves.easeOut]) =>
      CurvedAnimation(parent: _c, curve: Interval(a, b, curve: curve));

  @override
  Widget build(BuildContext context) {
    final logo = _iv(0, 0.65, Curves.easeOutBack);
    final word = _iv(0.35, 0.85, Curves.easeOutCubic);
    final tag = _iv(0.55, 1, Curves.easeOut);
    return ColoredBox(
      color: AppColors.primary,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: _iv(0, 0.35),
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.6, end: 1).animate(logo),
                child: RotationTransition(
                  turns: Tween<double>(begin: -0.03, end: 0).animate(logo),
                  child: Image.asset(
                    'assets/icon/app_icon_foreground.png',
                    width: 190,
                    height: 190,
                  ),
                ),
              ),
            ),
            FadeTransition(
              opacity: word,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.4),
                  end: Offset.zero,
                ).animate(word),
                child: const Text(
                  'Ledga',
                  style: TextStyle(
                    fontFamily: 'BricolageGrotesque',
                    fontWeight: FontWeight.w800,
                    fontSize: 44,
                    letterSpacing: -1.5,
                    color: Colors.white,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            FadeTransition(
              opacity: tag,
              child: Text(
                tr('Catat uangmu, tenang.', 'Track your money, calmly.'),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: Colors.white70,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
