import 'dart:io';

import 'package:flutter/material.dart';
import 'package:quick_actions/quick_actions.dart';

import 'home/home_screen.dart';
import 'investments/investments_screen.dart';
import 'settings/settings_screen.dart';
import 'transactions/add_transaction_sheet.dart';
import 'transactions/transactions_screen.dart';
import 'wallets/wallets_screen.dart';
import '../../core/l10n/l10n.dart';

/// Shell navigasi utama Ledga dengan bottom navigation bar.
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
    final content = IndexedStack(index: _currentIndex, children: _screens);
    final items = [
      (Icons.home_outlined, tr('Beranda', 'Home')),
      (Icons.swap_horiz_outlined, tr('Transaksi', 'Transactions')),
      (Icons.account_balance_wallet_outlined, tr('Dompet', 'Wallets')),
      (Icons.trending_up_outlined, tr('Investasi', 'Investments')),
      (Icons.settings_outlined, tr('Pengaturan', 'Settings')),
    ];
    return Scaffold(
      // Layar lebar (desktop) memakai navigasi samping.
      body: wide
          ? Row(children: [
              NavigationRail(
                selectedIndex: _currentIndex,
                onDestinationSelected: (i) => setState(() => _currentIndex = i),
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final (icon, label) in items)
                    NavigationRailDestination(
                        icon: Icon(icon), label: Text(label)),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: content),
            ])
          : content,
      bottomNavigationBar: wide ? null : NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: tr('Beranda', 'Home'),
          ),
          NavigationDestination(
            icon: Icon(Icons.swap_horiz_outlined),
            selectedIcon: Icon(Icons.swap_horiz),
            label: tr('Transaksi', 'Transactions'),
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: tr('Dompet', 'Wallets'),
          ),
          NavigationDestination(
            icon: Icon(Icons.trending_up_outlined),
            selectedIcon: Icon(Icons.trending_up),
            label: tr('Investasi', 'Investments'),
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: tr('Pengaturan', 'Settings'),
          ),
        ],
      ),
    );
  }
}
