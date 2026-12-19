import 'dart:io';

import '../widgets/ledga_controls.dart';
import 'package:flutter/material.dart';
import 'package:quick_actions/quick_actions.dart';

import 'home/home_screen.dart';
import 'investments/investments_screen.dart';
import 'settings/settings_screen.dart';
import 'transactions/add_transaction_sheet.dart';
import 'transactions/transactions_screen.dart';
import 'wallets/wallets_screen.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/ledga_icons.dart';
import '../widgets/window_chrome.dart';

/// Shell navigasi utama Ledga: bar pil melayang di ponsel, sidebar melayang
/// di layar lebar (desktop).
class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  int _currentIndex = 0;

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

  static const _screens = [
    HomeScreen(),
    TransactionsScreen(),
    WalletsScreen(),
    InvestmentsScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final content = _TabFade(index: _currentIndex, children: _screens);
    final items = [
      _NavItem(LedgaIcons.home, tr('Beranda', 'Home')),
      _NavItem(LedgaIcons.swap, tr('Transaksi', 'Transactions')),
      _NavItem(LedgaIcons.wallet, tr('Dompet', 'Wallets')),
      _NavItem(LedgaIcons.trend, tr('Investasi', 'Investments')),
      _NavItem(LedgaIcons.settings, tr('Pengaturan', 'Settings')),
    ];
    void select(int i) => setState(() => _currentIndex = i);

    return Scaffold(
      // Layar lebar (desktop) memakai sidebar; ponsel memakai bar pil.
      body: wide
          ? Row(children: [
              _Sidebar(
                items: items,
                selected: _currentIndex,
                onSelect: select,
                onAdd: () => showAddTransactionSheet(context),
              ),
              Expanded(child: content),
            ])
          : content,
      bottomNavigationBar: wide
          ? null
          : _PillNav(items: items, selected: _currentIndex, onSelect: select),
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

/// Sidebar desktop: panel melayang berwarna tinta dengan logo, menu, dan
/// tombol Catat.
class _Sidebar extends StatelessWidget {
  final List<_NavItem> items;
  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;

  const _Sidebar({
    required this.items,
    required this.selected,
    required this.onSelect,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.ledga;
    return Container(
      width: 220,
      // Di desktop, strip jendela (WindowChrome) sudah memberi jarak di atas.
      margin: EdgeInsets.fromLTRB(16, isDesktopPlatform ? 0 : 16, 8, 16),
      padding: const EdgeInsets.fromLTRB(14, 22, 14, 18),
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
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 22),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    'assets/icon/logo_mark.png',
                    width: 44,
                    height: 44,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Ledga',
                  style: TextStyle(
                    fontFamily: 'BricolageGrotesque',
                    fontWeight: FontWeight.w800,
                    fontSize: 24,
                    letterSpacing: -0.5,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: HoverSurface(
                radius: 24,
                color: i == selected ? AppColors.sun : Colors.transparent,
                hoverColor: i == selected
                    ? AppColors.sun
                    : Colors.white.withOpacity(0.09),
                onTap: () => onSelect(i),
                child: Builder(
                  builder: (context) => SizedBox(
                    height: 48,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          LedgaIcon(
                            items[i].icon,
                            color: i == selected ? AppColors.ink : l.navMuted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              items[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color:
                                    i == selected ? AppColors.ink : l.navMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          const Spacer(),
          HoverSurface(
            radius: 26,
            color: l.tangerine,
            hoverColor: Color.alphaBlend(
                Colors.white.withOpacity(0.18), l.tangerine),
            onTap: onAdd,
            child: Builder(
              builder: (context) => SizedBox(
                height: 52,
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
                        fontSize: 15,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
