import 'dart:io';

import '../widgets/ledga_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quick_actions/quick_actions.dart';

import 'home/home_screen.dart';
import 'investments/investments_screen.dart';
import 'budgets/budgets_screen.dart';
import 'calculator/calculator_screen.dart';
import 'debts/debts_screen.dart';
import 'goals/goals_screen.dart';
import 'more/more_screen.dart';
import 'recurring/recurring_screen.dart';
import 'settings/settings_screen.dart';
import 'tools/split_bill_screen.dart';
import 'tools/zakat_screen.dart';
import 'transactions/add_transaction_sheet.dart';
import 'transactions/transactions_screen.dart';
import 'wallets/wallets_screen.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/ledga_icons.dart';
import '../widgets/ai_bubble_overlay.dart';
import '../widgets/window_chrome.dart';

/// Satu pengamat untuk semua Navigator tab: memberi tahu gelembung AI saat
/// layar dibuka atau ditutup.
final AiBubbleRouteObserver _bubbleObserver = AiBubbleRouteObserver();

/// Tujuan navigasi utama. Lima yang pertama ada di bar bawah ponsel; di
/// desktop semuanya ada di sidebar. Setiap tujuan punya navigator sendiri di
/// dalam shell, jadi membuka layar apa pun (termasuk sub-layar seperti detail
/// transaksi) tidak pernah menutupi sidebar atau bar navigasi.
enum _Dest {
  home,
  transactions,
  wallets,
  investments,
  more,
  budgets,
  goals,
  debts,
  recurring,
  calculator,
  splitBill,
  zakat,
  settings,
}

/// Shell navigasi utama Ledga: bar pil melayang di ponsel, sidebar melayang
/// di layar lebar (desktop).
class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  _Dest _dest = _Dest.home;

  /// Tujuan yang sudah pernah dibuka; baru dibangun saat pertama dikunjungi
  /// lalu dipertahankan (posisi gulir dan isian tidak hilang).
  final Set<_Dest> _visited = {_Dest.home};
  final Map<_Dest, GlobalKey<NavigatorState>> _keys = {
    for (final d in _Dest.values) d: GlobalKey<NavigatorState>(),
  };

  @override
  void initState() {
    super.initState();
    // Shortcut saat ikon aplikasi ditekan lama. Kalau aplikasi terkunci,
    // form terbuka di bawah layar kunci (AppLockGate).
    if (!Platform.isAndroid && !Platform.isIOS) return;
    const actions = QuickActions();
    actions.initialize((type) {
      if (type == 'add_expense' && mounted) {
        showAddTransactionSheet(context, initialType: 'expense');
      }
    });
    actions.setShortcutItems(const [
      ShortcutItem(type: 'add_expense', localizedTitle: 'Tambah pengeluaran'),
    ]);
  }

  Widget _root(_Dest d) {
    switch (d) {
      case _Dest.home:
        return const HomeScreen();
      case _Dest.transactions:
        return const TransactionsScreen();
      case _Dest.wallets:
        return const WalletsScreen();
      case _Dest.investments:
        return const InvestmentsScreen();
      case _Dest.more:
        return const MoreScreen();
      case _Dest.budgets:
        return const BudgetsScreen();
      case _Dest.goals:
        return const GoalsScreen();
      case _Dest.debts:
        return const DebtsScreen();
      case _Dest.recurring:
        return const RecurringScreen();
      case _Dest.calculator:
        return const CalculatorScreen();
      case _Dest.splitBill:
        return const SplitBillScreen();
      case _Dest.zakat:
        return const ZakatScreen();
      case _Dest.settings:
        return const SettingsScreen();
    }
  }

  /// Pindah tujuan. Mengetuk tujuan yang sedang aktif kembali ke layar
  /// awalnya (menutup sub-layar yang terbuka).
  void _go(_Dest d) {
    if (d == _dest) {
      _keys[d]!.currentState?.popUntil((r) => r.isFirst);
      return;
    }
    setState(() {
      _dest = d;
      _visited.add(d);
    });
    AiBubbleLayout.instance.poke();
  }

  void _onBack() {
    final nav = _keys[_dest]!.currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
    } else if (_dest != _Dest.home) {
      setState(() => _dest = _Dest.home);
      AiBubbleLayout.instance.poke();
    } else if (Platform.isAndroid) {
      SystemNavigator.pop();
    }
  }

  /// Gelembung asisten AI mengambang di atas konten (di luar bar navigasi
  /// dan sidebar, jadi tidak pernah menutupinya).
  Widget _withBubble(Widget child) {
    return Stack(
      children: [
        Positioned.fill(child: child),
        const Positioned.fill(child: AiBubbleOverlay()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final content = _TabFade(
      index: _dest.index,
      children: [
        for (final d in _Dest.values)
          _visited.contains(d)
              ? TabActive(
                  active: d == _dest,
                  child: _TabNavigator(navKey: _keys[d]!, child: _root(d)),
                )
              : const SizedBox.shrink(),
      ],
    );
    final items = [
      _NavItem(LedgaIcons.home, tr('Beranda', 'Home')),
      _NavItem(LedgaIcons.swap, tr('Transaksi', 'Transactions')),
      _NavItem(LedgaIcons.wallet, tr('Dompet', 'Wallets')),
      _NavItem(LedgaIcons.trend, tr('Investasi', 'Investments')),
      _NavItem(LedgaIcons.category, tr('Lainnya', 'More')),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        // Tiap layar di dalam mengurus keyboard-nya sendiri.
        resizeToAvoidBottomInset: false,
        // Layar lebar (desktop) memakai sidebar; ponsel memakai bar pil.
        body: wide
            ? Row(children: [
                _Sidebar(
                  // Di desktop, "Lainnya" tidak perlu: isinya sudah ada di sidebar.
                  items: items.take(4).toList(),
                  selected: _dest,
                  onGo: _go,
                  onAdd: () => showAddTransactionSheet(context),
                ),
                // Seluruh area konten (layar utama maupun halaman yang dibuka)
                // memakai satu batas lebar, jadi ukurannya selalu sama. Batasnya
                // hanya berpengaruh di jendela yang sangat lebar.
                Expanded(
                  child: _withBubble(
                    Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1200),
                        child: content,
                      ),
                    ),
                  ),
                ),
              ])
            : _withBubble(content),
        // Bar disembunyikan saat keyboard terbuka supaya tidak memakan layar.
        bottomNavigationBar: wide || keyboardOpen
            ? null
            : _PillNav(
                items: items,
                // Layar Rencana/Alat/Pengaturan hidup di bawah "Lainnya".
                selected: _dest.index <= 4 ? _dest.index : 4,
                onSelect: (i) => _go(_Dest.values[i]),
              ),
      ),
    );
  }
}

/// Navigator bersarang untuk satu tujuan.
class _TabNavigator extends StatelessWidget {
  final GlobalKey<NavigatorState> navKey;
  final Widget child;

  const _TabNavigator({required this.navKey, required this.child});

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: navKey,
      observers: [_bubbleObserver],
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => child,
      ),
    );
  }
}

/// Pergantian tab dengan transisi memudar dan naik tipis. Semua tab tetap
/// hidup di [IndexedStack] sehingga state-nya tidak hilang.
class _TabFade extends StatefulWidget {
  final int index;
  final List<Widget> children;

  const _TabFade({required this.index, required this.children});

  @override
  State<_TabFade> createState() => _TabFadeState();
}

class _TabFadeState extends State<_TabFade>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );

  @override
  void didUpdateWidget(_TabFade old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index &&
        !MediaQuery.of(context).disableAnimations) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.012),
          end: Offset.zero,
        ).animate(curved),
        child: IndexedStack(index: widget.index, children: widget.children),
      ),
    );
  }
}

class _NavItem {
  final String icon;
  final String label;

  const _NavItem(this.icon, this.label);
}

/// Bar navigasi bawah berbentuk pil yang melayang. Item aktif melebar dan
/// menampilkan labelnya dengan latar kuning.
class _PillNav extends StatelessWidget {
  final List<_NavItem> items;
  final int selected;
  final ValueChanged<int> onSelect;

  const _PillNav({
    required this.items,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.ledga;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        // Lebar pil mengikuti isinya (bukan memenuhi layar) supaya ikon
        // tidak terpisah jauh; FittedBox menjaga agar tetap muat di layar sempit.
        child: Align(
          heightFactor: 1,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: l.nav,
                borderRadius: BorderRadius.circular(32),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < items.length; i++)
                    Semantics(
                      button: true,
                      selected: i == selected,
                      label: items[i].label,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelect(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          height: 48,
                          constraints: const BoxConstraints(minWidth: 48),
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: EdgeInsets.symmetric(
                            horizontal: i == selected ? 16 : 0,
                          ),
                          decoration: BoxDecoration(
                            color: i == selected
                                ? AppColors.sun
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              LedgaIcon(
                                items[i].icon,
                                color: i == selected
                                    ? AppColors.ink
                                    : l.navMuted,
                              ),
                              if (i == selected) ...[
                                const SizedBox(width: 8),
                                Text(
                                  items[i].label,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontFamily: 'PlusJakartaSans',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sidebar desktop: panel melayang berwarna tinta dengan logo, menu utama,
/// bagian Rencana dan Alat (langsung membuka layarnya), lalu Pengaturan dan
/// tombol Catat di bawah.
class _Sidebar extends StatelessWidget {
  final List<_NavItem> items;
  final _Dest selected;
  final ValueChanged<_Dest> onGo;
  final VoidCallback onAdd;

  const _Sidebar({
    required this.items,
    required this.selected,
    required this.onGo,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.ledga;
    return Container(
      width: 220,
      margin: EdgeInsets.fromLTRB(16, isDesktopPlatform ? 0 : 16, 8, 16),
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 16),
      decoration: BoxDecoration(
        color: l.nav,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(32),
          topRight: Radius.circular(32),
          bottomRight: Radius.circular(32),
          bottomLeft: Radius.circular(12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: Image.asset(
                    'assets/icon/logo_mark.png',
                    width: 40,
                    height: 40,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Ledga',
                  style: TextStyle(
                    fontFamily: 'BricolageGrotesque',
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                    letterSpacing: -0.5,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          // Bagian tengah bisa digulir supaya tidak meluap di jendela pendek.
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (var i = 0; i < items.length; i++)
                  _SideItem(
                    icon: items[i].icon,
                    label: items[i].label,
                    selected: _Dest.values[i] == selected,
                    onTap: () => onGo(_Dest.values[i]),
                  ),
                _SideLabel(tr('Rencana', 'Plans')),
                _SideItem(
                  icon: LedgaIcons.coins,
                  label: tr('Anggaran', 'Budgets'),
                  selected: selected == _Dest.budgets,
                  onTap: () => onGo(_Dest.budgets),
                ),
                _SideItem(
                  icon: LedgaIcons.flag,
                  label: tr('Target tabungan', 'Savings goals'),
                  selected: selected == _Dest.goals,
                  onTap: () => onGo(_Dest.goals),
                ),
                _SideItem(
                  icon: LedgaIcons.bank,
                  label: tr('Utang & piutang', 'Debts'),
                  selected: selected == _Dest.debts,
                  onTap: () => onGo(_Dest.debts),
                ),
                _SideItem(
                  icon: LedgaIcons.repeat,
                  label: tr('Transaksi berulang', 'Recurring'),
                  selected: selected == _Dest.recurring,
                  onTap: () => onGo(_Dest.recurring),
                ),
                _SideLabel(tr('Alat', 'Tools')),
                _SideItem(
                  icon: LedgaIcons.calculator,
                  label: tr('Kalkulator', 'Calculator'),
                  selected: selected == _Dest.calculator,
                  onTap: () => onGo(_Dest.calculator),
                ),
                _SideItem(
                  icon: LedgaIcons.receipt,
                  label: 'Split bill',
                  selected: selected == _Dest.splitBill,
                  onTap: () => onGo(_Dest.splitBill),
                ),
                _SideItem(
                  icon: LedgaIcons.heart,
                  label: 'Zakat',
                  selected: selected == _Dest.zakat,
                  onTap: () => onGo(_Dest.zakat),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _SideItem(
            icon: LedgaIcons.settings,
            label: tr('Pengaturan', 'Settings'),
            selected: selected == _Dest.settings,
            onTap: () => onGo(_Dest.settings),
          ),
          const SizedBox(height: 6),
          HoverSurface(
            radius: 24,
            color: l.tangerine,
            hoverColor:
                Color.alphaBlend(Colors.white.withOpacity(0.18), l.tangerine),
            onTap: onAdd,
            child: SizedBox(
              height: 48,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const LedgaIcon(LedgaIcons.plus, color: AppColors.ink),
                  const SizedBox(width: 8),
                  Text(
                    tr('Catat', 'Add'),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SideLabel extends StatelessWidget {
  final String text;

  const _SideLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: Color(0xFF6F8D8B),
        ),
      ),
    );
  }
}

class _SideItem extends StatelessWidget {
  final String icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SideItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.ledga;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: HoverSurface(
        radius: 20,
        color: selected ? AppColors.sun : Colors.transparent,
        hoverColor:
            selected ? AppColors.sun : Colors.white.withOpacity(0.09),
        onTap: onTap,
        child: SizedBox(
          height: 40,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                LedgaIcon(
                  icon,
                  size: 20,
                  color: selected ? AppColors.ink : l.navMuted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: selected ? AppColors.ink : l.navMuted,
                    ),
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
