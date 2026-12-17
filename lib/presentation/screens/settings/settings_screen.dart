import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backup/lan_sync_screen.dart';
import '../backup/auto_backup_screen.dart';
import '../tools/split_bill_screen.dart';
import '../tools/zakat_screen.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/repositories/exchange_rate_repository.dart';
import '../../providers/exchange_rate_provider.dart';
import '../../providers/theme_provider.dart';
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

/// Layar pengaturan: tema aplikasi, kurs mata uang manual, dan info lainnya.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final exchangeRate = ref.watch(exchangeRateProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Pengaturan', 'Settings')),
      ),
      body: SafeArea(
        child: ListView(
          children: [
            _SectionHeader(title: tr('Tampilan', 'Appearance')),
            RadioListTile<ThemeMode>(
              title: Text(tr('Ikuti sistem', 'Follow system')),
              value: ThemeMode.system,
              groupValue: themeMode,
              onChanged: (mode) {
                if (mode != null) {
                  ref.read(themeModeProvider.notifier).setThemeMode(mode);
                }
              },
            ),
            RadioListTile<ThemeMode>(
              title: Text(tr('Terang', 'Light')),
              value: ThemeMode.light,
              groupValue: themeMode,
              onChanged: (mode) {
                if (mode != null) {
                  ref.read(themeModeProvider.notifier).setThemeMode(mode);
                }
              },
            ),
            RadioListTile<ThemeMode>(
              title: Text(tr('Gelap', 'Dark')),
              value: ThemeMode.dark,
              groupValue: themeMode,
              onChanged: (mode) {
                if (mode != null) {
                  ref.read(themeModeProvider.notifier).setThemeMode(mode);
                }
              },
            ),
            const Divider(),
            _SectionHeader(title: tr('Transaksi', 'Transactions')),
            ListTile(
              leading: const Icon(Icons.category_outlined),
              title: Text(tr('Kelola Kategori', 'Manage categories')),
              subtitle: Text(tr('Tambah, edit, atau hapus kategori transaksi', 'Add, edit, or delete transaction categories')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const ManageCategoriesScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.savings_outlined),
              title: Text(tr('Anggaran', 'Budgets')),
              subtitle: Text(tr('Batas pengeluaran per kategori (opsional)', 'Spending limit per category (optional)')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BudgetsScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.language),
              title: Text(tr('Bahasa', 'Language')),
              trailing: DropdownButton<String>(
                value: L10n.choice,
                underline: const SizedBox.shrink(),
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
            ListTile(
              leading: const Icon(Icons.wifi),
              title: Text(tr('Sinkron WiFi', 'WiFi sync')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LanSyncScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.backup_outlined),
              title: Text(tr('Backup otomatis', 'Auto backup')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AutoBackupScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.call_split),
              title: Text(tr('Split bill', 'Split bill')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SplitBillScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.volunteer_activism_outlined),
              title: Text(tr('Zakat mal', 'Zakat')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ZakatScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.calculate_outlined),
              title: Text(tr('Kalkulator', 'Calculator')),
              subtitle: Text(tr('Proyeksi investasi, bunga, dan pajak', 'Investment, interest, and tax projections')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CalculatorScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: Text(tr('Target Tabungan', 'Savings goals')),
              subtitle: Text(tr('Dana darurat, liburan, gadget, dll.', 'Emergency fund, holiday, gadgets, etc.')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const GoalsScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.handshake_outlined),
              title: Text(tr('Utang & Piutang', 'Debts & receivables')),
              subtitle: Text(tr('Bank, pinjol, teman, keluarga', 'Banks, lenders, friends, family')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DebtsScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.event_repeat_outlined),
              title: Text(tr('Transaksi Berulang', 'Recurring transactions')),
              subtitle: Text(tr('Gaji, kos, internet, langganan', 'Salary, rent, internet, subscriptions')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RecurringScreen()),
                );
              },
            ),
            const Divider(),
            _SectionHeader(title: tr('Mata uang', 'Currency')),
            ListTile(
              leading: const Icon(Icons.currency_exchange_outlined),
              title: Text(tr('Kurs USD ke IDR', 'USD to IDR rate')),
              subtitle: Text(
                exchangeRate.rate != null
                    ? '1 USD = ${CurrencyFormatter.format(exchangeRate.rate!, currencyCode: 'IDR')} '
                        '(${exchangeRate.mode == ExchangeRateMode.manual ? tr('Manual', 'Manual') : tr('Otomatis', 'Automatic')})'
                    : tr('Belum diatur', 'Not set'),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const ExchangeRateScreen(),
                  ),
                );
              },
            ),
            const Divider(),
            _SectionHeader(title: tr('Keamanan', 'Security')),
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: Text(tr('Kunci Aplikasi', 'App lock')),
              subtitle: Text(ref.watch(appLockProvider).enabled
                  ? 'Aktif (PIN${ref.watch(appLockProvider).biometricEnabled ? ' + biometrik' : ''})'
                  : tr('PIN atau sidik jari saat membuka aplikasi', 'PIN or fingerprint when opening the app')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AppLockSettingsScreen()),
                );
              },
            ),
            const Divider(),
            _SectionHeader(title: tr('Pengingat', 'Reminders')),
            ListTile(
              leading: const Icon(Icons.backup_outlined),
              title: Text(tr('Pengingat Backup', 'Backup reminder')),
              subtitle: Text(tr('Notifikasi agar tidak lupa membackup data', 'Notification so you don’t forget to back up')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BackupReminderScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.event_available_outlined),
              title: Text(tr('Pengingat Cicilan & Anggaran', 'Installment & budget reminders')),
              subtitle: Text(tr('Jatuh tempo cicilan/utang dan batas anggaran', 'Due dates and budget limits')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AutoRemindersScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: Text(tr('Pengingat Pajak', 'Tax reminders')),
              subtitle: Text(tr('Pajak kendaraan, PBB, lapor SPT, dll.', 'Vehicle tax, property tax, annual filing, etc.')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TaxRemindersScreen()),
                );
              },
            ),
            const Divider(),
            _SectionHeader(title: tr('Data', 'Data')),
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(tr('Ekspor Laporan', 'Export report')),
              subtitle: Text(tr('Ringkasan dan transaksi ke PDF atau CSV', 'Summary and transactions to PDF or CSV')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ExportReportScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.import_export_outlined),
              title: Text(tr('Export & Import Data', 'Export & import data')),
              subtitle: Text(tr('Backup atau pulihkan seluruh data, dengan enkripsi opsional', 'Back up or restore all data, with optional encryption')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const BackupScreen(),
                  ),
                );
              },
            ),
            const Divider(),
            _SectionHeader(title: tr('Tentang', 'About')),
            ListTile(
              leading: Icon(Icons.info_outline),
              title: Text(AppConstants.appName),
              subtitle: Text(tr('Pencatat keuangan pribadi, 100% offline.', 'Personal finance tracker, 100% offline.')),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
