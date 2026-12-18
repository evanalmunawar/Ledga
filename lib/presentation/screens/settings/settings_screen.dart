import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backup/lan_sync_screen.dart';
import '../backup/auto_backup_screen.dart';
import '../tools/split_bill_screen.dart';
import '../tools/zakat_screen.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/ledga_icons.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/repositories/exchange_rate_repository.dart';
import '../../providers/exchange_rate_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/ledga_controls.dart';
import '../../widgets/ledga_tile.dart';
import '../backup/backup_screen.dart';
import '../exchange_rate/exchange_rate_screen.dart';
import '../budgets/budgets_screen.dart';
import '../calculator/calculator_screen.dart';
import '../debts/debts_screen.dart';
import '../goals/goals_screen.dart';
import '../recurring/recurring_screen.dart';
import '../export/export_report_screen.dart';
import '../reminders/auto_reminders_screen.dart';
import '../reminders/backup_reminder_screen.dart';
import '../security/app_lock_settings_screen.dart';
import '../../providers/app_lock_provider.dart';
import '../reminders/tax_reminders_screen.dart';
import 'manage_categories_screen.dart';
import '../../../core/l10n/l10n.dart';

/// Layar pengaturan: tampilan, keuangan, alat, keamanan, pengingat, dan data.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final exchangeRate = ref.watch(exchangeRateProvider);
    final lock = ref.watch(appLockProvider);

    void open(Widget screen) => Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Pengaturan', 'Settings')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _Group(
              title: tr('Tampilan', 'Appearance'),
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                            value: ThemeMode.system,
                            label: Text(tr('Sistem', 'System'))),
                        ButtonSegment(
                            value: ThemeMode.light,
                            label: Text(tr('Terang', 'Light'))),
                        ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text(tr('Gelap', 'Dark'))),
                      ],
                      selected: {themeMode},
                      onSelectionChanged: (selection) => ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(selection.first),
                    ),
                  ),
                ),
                _SettingsRow(
                  icon: LedgaIcons.globe,
                  title: tr('Bahasa', 'Language'),
                  tone: 1,
                  trailing: LedgaSelect<String>(
                    value: L10n.choice,
                    items: [
                      DropdownMenuItem(
                          value: 'auto', child: Text(tr('Otomatis', 'Automatic'))),
                      const DropdownMenuItem(
                          value: 'id', child: Text('Indonesia')),
                      const DropdownMenuItem(value: 'en', child: Text('English')),
                    ],
                    onChanged: (v) => L10n.set(v ?? 'auto'),
                  ),
                ),
              ],
            ),
            _Group(
              title: tr('Keuangan', 'Finance'),
              children: [
                _SettingsRow(
                  icon: LedgaIcons.category,
                  title: tr('Kelola Kategori', 'Manage categories'),
                  subtitle: tr('Tambah, edit, atau hapus kategori transaksi', 'Add, edit, or delete transaction categories'),
                  onTap: () => open(const ManageCategoriesScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.coins,
                  title: tr('Anggaran', 'Budgets'),
                  subtitle: tr('Batas pengeluaran per kategori (opsional)', 'Spending limit per category (optional)'),
                  tone: 1,
                  onTap: () => open(const BudgetsScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.flag,
                  title: tr('Target Tabungan', 'Savings goals'),
                  subtitle: tr('Dana darurat, liburan, gadget, dll.', 'Emergency fund, holiday, gadgets, etc.'),
                  tone: 2,
                  onTap: () => open(const GoalsScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.bank,
                  title: tr('Utang & Piutang', 'Debts & receivables'),
                  subtitle: tr('Bank, pinjol, teman, keluarga', 'Banks, lenders, friends, family'),
                  onTap: () => open(const DebtsScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.repeat,
                  title: tr('Transaksi Berulang', 'Recurring transactions'),
                  subtitle: tr('Gaji, kos, internet, langganan', 'Salary, rent, internet, subscriptions'),
                  tone: 1,
                  onTap: () => open(const RecurringScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.dollar,
                  title: tr('Kurs USD ke IDR', 'USD to IDR rate'),
                  subtitle: exchangeRate.rate != null
                      ? '1 USD = ${CurrencyFormatter.format(exchangeRate.rate!, currencyCode: 'IDR')} '
                          '(${exchangeRate.mode == ExchangeRateMode.manual ? tr('Manual', 'Manual') : tr('Otomatis', 'Automatic')})'
                      : tr('Belum diatur', 'Not set'),
                  tone: 2,
                  onTap: () => open(const ExchangeRateScreen()),
                ),
              ],
            ),
            _Group(
              title: tr('Alat', 'Tools'),
              children: [
                _SettingsRow(
                  icon: LedgaIcons.calculator,
                  title: tr('Kalkulator', 'Calculator'),
                  subtitle: tr('Proyeksi investasi, bunga, dan pajak', 'Investment, interest, and tax projections'),
                  onTap: () => open(const CalculatorScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.receipt,
                  title: tr('Split bill', 'Split bill'),
                  tone: 1,
                  onTap: () => open(const SplitBillScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.heart,
                  title: tr('Zakat mal', 'Zakat'),
                  tone: 2,
                  onTap: () => open(const ZakatScreen()),
                ),
              ],
            ),
            _Group(
              title: tr('Keamanan', 'Security'),
              children: [
                _SettingsRow(
                  icon: LedgaIcons.lock,
                  title: tr('Kunci Aplikasi', 'App lock'),
                  subtitle: lock.enabled
                      ? 'Aktif (PIN${lock.biometricEnabled ? ' + biometrik' : ''})'
                      : tr('PIN atau sidik jari saat membuka aplikasi', 'PIN or fingerprint when opening the app'),
                  onTap: () => open(const AppLockSettingsScreen()),
                ),
              ],
            ),
            _Group(
              title: tr('Pengingat', 'Reminders'),
              children: [
                _SettingsRow(
                  icon: LedgaIcons.cloud,
                  title: tr('Pengingat Backup', 'Backup reminder'),
                  subtitle: tr('Notifikasi agar tidak lupa membackup data', 'Notification so you don’t forget to back up'),
                  onTap: () => open(const BackupReminderScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.calendarCheck,
                  title: tr('Pengingat Cicilan & Anggaran', 'Installment & budget reminders'),
                  subtitle: tr('Jatuh tempo cicilan/utang dan batas anggaran', 'Due dates and budget limits'),
                  tone: 1,
                  onTap: () => open(const AutoRemindersScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.bell,
                  title: tr('Pengingat Pajak', 'Tax reminders'),
                  subtitle: tr('Pajak kendaraan, PBB, lapor SPT, dll.', 'Vehicle tax, property tax, annual filing, etc.'),
                  tone: 2,
                  onTap: () => open(const TaxRemindersScreen()),
                ),
              ],
            ),
            _Group(
              title: tr('Data', 'Data'),
              children: [
                _SettingsRow(
                  icon: LedgaIcons.doc,
                  title: tr('Ekspor Laporan', 'Export report'),
                  subtitle: tr('Ringkasan dan transaksi ke PDF atau CSV', 'Summary and transactions to PDF or CSV'),
                  onTap: () => open(const ExportReportScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.download,
                  title: tr('Export & Import Data', 'Export & import data'),
                  subtitle: tr('Backup atau pulihkan seluruh data, dengan enkripsi opsional', 'Back up or restore all data, with optional encryption'),
                  tone: 1,
                  onTap: () => open(const BackupScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.cloud,
                  title: tr('Backup otomatis', 'Auto backup'),
                  tone: 2,
                  onTap: () => open(const AutoBackupScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.wifi,
                  title: tr('Sinkron WiFi', 'WiFi sync'),
                  onTap: () => open(const LanSyncScreen()),
                ),
              ],
            ),
            _Group(
              title: tr('Tentang', 'About'),
              children: [
                _SettingsRow(
                  icon: LedgaIcons.info,
                  title: AppConstants.appName,
                  subtitle: tr('Pencatat keuangan pribadi, 100% offline.', 'Personal finance tracker, 100% offline.'),
                  tone: 1,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu kelompok pengaturan: judul kecil di atas, lalu panel membulat berisi
/// baris-baris yang dipisah garis tipis.
class _Group extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _Group({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(Divider(
          height: 1,
          indent: 76,
          endIndent: 16,
          color: s.outlineVariant,
        ));
      }
      rows.add(children[i]);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: s.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Material(
              color: s.surfaceContainer,
              child: Column(children: rows),
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu baris pengaturan dengan ubin ikon berwarna. [tone] memilih warna
/// ubin (0 teal, 1 kuning, 2 lilac) supaya daftar terasa hidup.
class _SettingsRow extends StatelessWidget {
  final String icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final int tone;

  const _SettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.tone = 0,
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final colors = tone == 1
        ? TileColors.sun(context)
        : tone == 2
            ? TileColors.lilac(context)
            : TileColors.primary(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: HoverSurface(
        radius: 22,
        onTap: onTap,
        child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            LedgaTile(markup: icon, colors: colors, size: 40, radius: 14),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(fontSize: 12, color: s.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              LedgaIcon(LedgaIcons.chevronRight,
                  size: 20, color: s.onSurfaceVariant),
          ],
        ),
      ),
    ));
  }
}
