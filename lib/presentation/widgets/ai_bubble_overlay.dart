import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/ledga_icons.dart';
import '../providers/ai_providers.dart';
import '../screens/ai/ai_chat_sheet.dart';

/// Pemberi tahu bahwa tata letak layar berubah (ganti tab, buka/tutup
/// sub-layar), supaya gelembung memeriksa ulang apakah ia menutupi tombol.
class AiBubbleLayout extends ChangeNotifier {
  AiBubbleLayout._();

  static final AiBubbleLayout instance = AiBubbleLayout._();

  void poke() => notifyListeners();
}

/// Dipasang di Navigator tiap tab: setiap layar dibuka atau ditutup,
/// gelembung diminta memeriksa ulang posisinya.
class AiBubbleRouteObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      AiBubbleLayout.instance.poke();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      AiBubbleLayout.instance.poke();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      AiBubbleLayout.instance.poke();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      AiBubbleLayout.instance.poke();
}

/// Menandai apakah sebuah tab sedang tampil. Tab yang tidak aktif tetap ada
/// di pohon widget, jadi tombol di dalamnya tidak boleh dihitung.
class TabActive extends InheritedWidget {
  final bool active;

  const TabActive({super.key, required this.active, required super.child});

  @override
  bool updateShouldNotify(TabActive oldWidget) => oldWidget.active != active;
}

enum _BubbleMode { docked, active, dragging }

/// Gelembung asisten AI yang mengambang di atas konten.
///
/// - Diam sekitar 3 detik: menempel ke tepi terdekat sebagai tab setengah
///   menyelip.
/// - Diketuk saat jadi tab: muncul penuh. Diketuk saat penuh: membuka chat.
/// - Digeser lalu dilepas: tetap berupa gelembung penuh di tepi terdekat,
///   lalu kembali menyelip setelah diam.
/// - Tidak pernah menutupi tombol Catat (FloatingActionButton): kalau
///   terlepas di dekatnya, ia bergeser sendiri ke tempat kosong terdekat.
///   Area di bawah (bar navigasi) berada di luar jangkauannya.
class AiBubbleOverlay extends ConsumerStatefulWidget {
  const AiBubbleOverlay({super.key});

  @override
  ConsumerState<AiBubbleOverlay> createState() => _AiBubbleOverlayState();
}

class _AiBubbleOverlayState extends ConsumerState<AiBubbleOverlay> {
  static const double _size = 52;
  static const double _margin = 8;
  static const double _peek = 24;
  static const Duration _idleDelay = Duration(seconds: 3);
  static const _prefRight = 'ai_bubble_right';
  static const _prefY = 'ai_bubble_y';

  final GlobalKey _areaKey = GlobalKey();

  bool _right = true;
  double _yFrac = 0.45;
  _BubbleMode _mode = _BubbleMode.active;
  Offset _dragPos = Offset.zero;
  List<Rect> _obstacles = const [];
  bool _chatOpen = false;
  Timer? _idleTimer;
  Timer? _layoutTimer;

  // Posisi yang sedang digambar (kiri-atas), dipakai saat drag dimulai.
  double _curX = 0;
  double _curY = 0;

  @override
  void initState() {
    super.initState();
    AiBubbleLayout.instance.addListener(_onLayoutChanged);
    _loadPosition();
    _armIdle();
    _onLayoutChanged();
  }

  @override
  void dispose() {
    AiBubbleLayout.instance.removeListener(_onLayoutChanged);
    _idleTimer?.cancel();
    _layoutTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadPosition() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _right = prefs.getBool(_prefRight) ?? true;
      _yFrac = (prefs.getDouble(_prefY) ?? 0.45).clamp(0.0, 1.0);
    });
  }

  Future<void> _savePosition() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefRight, _right);
    await prefs.setDouble(_prefY, _yFrac);
  }

  void _armIdle() {
    _idleTimer?.cancel();
    _idleTimer = Timer(_idleDelay, () {
      if (!mounted || _chatOpen || _mode != _BubbleMode.active) return;
      setState(() => _mode = _BubbleMode.docked);
    });
  }

  void _onLayoutChanged() {
    // Beri waktu animasi transisi layar dan animasi tombol selesai dulu.
    _layoutTimer?.cancel();
    _layoutTimer = Timer(const Duration(milliseconds: 420), _refreshObstacles);
  }

  /// Cari tombol Catat (FloatingActionButton) yang sedang benar-benar tampil.
  List<Element> _visibleButtons() {
    final found = <Element>[];
    void visit(Element e) {
      final w = e.widget;
      if (w is Offstage && w.offstage) return;
      if (w is TabActive && !w.active) return;
      if (w is FloatingActionButton) {
        found.add(e);
        return;
      }
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    // Layar yang tertutup layar lain tetap ada di pohon tetapi tidak
    // digambar; animasinya dimatikan, jadi bisa dikenali lewat TickerMode.
    return found.where((e) => TickerMode.of(e)).toList();
  }

  void _refreshObstacles() {
    if (!mounted || _mode == _BubbleMode.dragging) return;
    final area = _areaKey.currentContext?.findRenderObject();
    if (area is! RenderBox || !area.attached || !area.hasSize) return;
    final rects = <Rect>[];
    for (final e in _visibleButtons()) {
      try {
        final ro = e.renderObject;
        if (ro is RenderBox && ro.attached && ro.hasSize) {
          final topLeft = area.globalToLocal(ro.localToGlobal(Offset.zero));
          rects.add((topLeft & ro.size).inflate(10));
        }
      } catch (_) {
        // Tombol sedang dibongkar; lewati.
      }
    }
    setState(() => _obstacles = rects);
  }

  /// Kolom tempat gelembung berada saat tampil penuh.
  double _fullX(double width) => _right ? width - _size - _margin : _margin;

  double _dockX(double width) => _right ? width - _peek : -(_size - _peek);

  /// Posisi vertikal yang diinginkan, digeser ke tempat kosong terdekat
  /// bila menabrak tombol.
  double _resolveY(double want, Size area, EdgeInsets pad) {
    final minY = pad.top + 72;
    final maxY = area.height - _size - 12;
    if (maxY <= minY) return minY;
    final left = _fullX(area.width);
    final right = left + _size;
    final blocking =
        _obstacles.where((r) => r.right > left && r.left < right).toList();
    bool free(double y) =>
        blocking.every((r) => y + _size <= r.top || y >= r.bottom);
    final target = want.clamp(minY, maxY).toDouble();
    if (free(target)) return target;
    final candidates = <double>[
      for (final r in blocking) ...[r.top - _size, r.bottom],
    ].where((y) => y >= minY && y <= maxY && free(y)).toList()
      ..sort((a, b) => (a - target).abs().compareTo((b - target).abs()));
    return candidates.isEmpty ? target : candidates.first;
  }

  void _startDrag() {
    _idleTimer?.cancel();
    final area = _areaKey.currentContext?.size;
    final x = area == null ? _curX : _fullX(area.width);
    setState(() {
      _dragPos = Offset(x, _curY);
      _mode = _BubbleMode.dragging;
    });
  }

  void _updateDrag(Offset delta, Size area, EdgeInsets pad) {
    if (_mode != _BubbleMode.dragging) return;
    final x = (_dragPos.dx + delta.dx).clamp(0.0, area.width - _size);
    final y = (_dragPos.dy + delta.dy).clamp(pad.top, area.height - _size);
    setState(() => _dragPos = Offset(x.toDouble(), y.toDouble()));
  }

  void _endDrag(Size area) {
    if (_mode != _BubbleMode.dragging) return;
    final centerX = _dragPos.dx + _size / 2;
    setState(() {
      _right = centerX >= area.width / 2;
      _yFrac = (_dragPos.dy / area.height).clamp(0.0, 1.0);
      _mode = _BubbleMode.active;
    });
    _savePosition();
    _armIdle();
    _refreshObstacles();
  }

  Future<void> _onTap() async {
    if (_mode == _BubbleMode.docked) {
      setState(() => _mode = _BubbleMode.active);
      _armIdle();
      return;
    }
    _idleTimer?.cancel();
    _chatOpen = true;
    await showAiChatSheet(context);
    _chatOpen = false;
    if (!mounted) return;
    setState(() => _mode = _BubbleMode.active);
    _armIdle();
  }

  @override
  Widget build(BuildContext context) {
    final visible = ref.watch(aiConfigProvider.select((c) => c.bubbleVisible));
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (!visible || keyboardOpen) return const SizedBox.shrink();
    final pad = MediaQuery.paddingOf(context);

    return LayoutBuilder(
      builder: (context, c) {
        final area = Size(c.maxWidth, c.maxHeight);
        final dragging = _mode == _BubbleMode.dragging;
        final docked = _mode == _BubbleMode.docked;
        final double x;
        final double y;
        if (dragging) {
          x = _dragPos.dx;
          y = _dragPos.dy;
        } else {
          y = _resolveY(_yFrac * area.height, area, pad);
          x = docked ? _dockX(area.width) : _fullX(area.width);
        }
        _curX = x;
        _curY = y;
        return Stack(
          key: _areaKey,
          children: [
            AnimatedPositioned(
              duration:
                  dragging ? Duration.zero : const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              left: x,
              top: y,
              width: _size,
              height: _size,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _onTap,
                onPanStart: (_) => _startDrag(),
                onPanUpdate: (d) => _updateDrag(d.delta, area, pad),
                onPanEnd: (_) => _endDrag(area),
                onPanCancel: () => _endDrag(area),
                child: _BubbleFace(
                  docked: docked,
                  dragging: dragging,
                  rightSide: _right,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BubbleFace extends StatelessWidget {
  final bool docked;
  final bool dragging;
  final bool rightSide;

  const _BubbleFace({
    required this.docked,
    required this.dragging,
    required this.rightSide,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.ledga;
    return Semantics(
      button: true,
      label: tr('Asisten AI', 'AI assistant'),
      child: AnimatedScale(
        scale: dragging ? 1.1 : 1,
        duration: const Duration(milliseconds: 160),
        child: AnimatedOpacity(
          opacity: docked ? 0.85 : 1,
          duration: const Duration(milliseconds: 200),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            // Saat menyelip, ikon bergeser ke sisi yang masih kelihatan.
            alignment: docked
                ? Alignment(rightSide ? -0.55 : 0.55, 0)
                : Alignment.center,
            decoration: BoxDecoration(
              color: l.nav,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.sun.withAlpha(90), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: const Color(0x40000000),
                  blurRadius: dragging ? 24 : 12,
                  offset: Offset(0, dragging ? 10 : 4),
                ),
              ],
            ),
            child: const LedgaIcon(
              LedgaIcons.sparkle,
              size: 24,
              color: AppColors.sun,
            ),
          ),
        ),
      ),
    );
  }
}
