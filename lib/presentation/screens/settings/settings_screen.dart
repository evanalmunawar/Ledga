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

/// Layar pengaturan: tema aplikasi, kurs mata uang manual, dan info lainnya.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final exchangeRate = ref.watch(exchangeRateProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
      ),
      body: SafeArea(
        child: ListView(
          children: [
            const _SectionHeader(title: 'Tampilan'),
            RadioListTile<ThemeMode>(
              title: const Text('Ikuti sistem'),
              value: ThemeMode.system,
              groupValue: themeMode,
              onChanged: (mode) {
                if (mode != null) {
                  ref.read(themeModeProvider.notifier).setThemeMode(mode);
                }
              },
            ),
            RadioListTile<ThemeMode>(
              title: const Text('Terang'),
              value: ThemeMode.light,
              groupValue: themeMode,
              onChanged: (mode) {
                if (mode != null) {
                  ref.read(themeModeProvider.notifier).setThemeMode(mode);
                }
              },
            ),
            RadioListTile<ThemeMode>(
              title: const Text('Gelap'),
              value: ThemeMode.dark,
              groupValue: themeMode,
              onChanged: (mode) {
                if (mode != null) {
                  ref.read(themeModeProvider.notifier).setThemeMode(mode);
                }
              },
            ),
            const Divider(),
            const _SectionHeader(title: 'Transaksi'),
            ListTile(
              leading: const Icon(Icons.category_outlined),
              title: const Text('Kelola Kategori'),
              subtitle: const Text('Tambah, edit, atau hapus kategori transaksi'),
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
              title: const Text('Anggaran'),
              subtitle: const Text('Batas pengeluaran per kategori (opsional)'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BudgetsScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.wifi),
              title: const Text('Sinkron WiFi'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LanSyncScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.backup_outlined),
              title: const Text('Backup otomatis'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AutoBackupScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.call_split),
              title: const Text('Split bill'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SplitBillScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.volunteer_activism_outlined),
              title: const Text('Zakat mal'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ZakatScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.calculate_outlined),
              title: const Text('Kalkulator'),
              subtitle: const Text('Proyeksi investasi, bunga, dan pajak'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CalculatorScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Target Tabungan'),
              subtitle: const Text('Dana darurat, liburan, gadget, dll.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const GoalsScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.handshake_outlined),
              title: const Text('Utang & Piutang'),
              subtitle: const Text('Bank, pinjol, teman, keluarga'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DebtsScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.event_repeat_outlined),
              title: const Text('Transaksi Berulang'),
              subtitle: const Text('Gaji, kos, internet, langganan'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RecurringScreen()),
                );
              },
            ),
            const Divider(),
            const _SectionHeader(title: 'Mata uang'),
            ListTile(
              leading: const Icon(Icons.currency_exchange_outlined),
              title: const Text('Kurs USD ke IDR'),
              subtitle: Text(
                exchangeRate.rate != null
                    ? '1 USD = ${CurrencyFormatter.format(exchangeRate.rate!, currencyCode: 'IDR')} '
                        '(${exchangeRate.mode == ExchangeRateMode.manual ? 'Manual' : 'Otomatis'})'
                    : 'Belum diatur',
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
            const _SectionHeader(title: 'Keamanan'),
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('Kunci Aplikasi'),
              subtitle: Text(ref.watch(appLockProvider).enabled
                  ? 'Aktif (PIN${ref.watch(appLockProvider).biometricEnabled ? ' + biometrik' : ''})'
                  : 'PIN atau sidik jari saat membuka aplikasi'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AppLockSettingsScreen()),
                );
              },
            ),
            const Divider(),
            const _SectionHeader(title: 'Pengingat'),
            ListTile(
              leading: const Icon(Icons.backup_outlined),
              title: const Text('Pengingat Backup'),
              subtitle: const Text('Notifikasi agar tidak lupa membackup data'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BackupReminderScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.event_available_outlined),
              title: const Text('Pengingat Cicilan & Anggaran'),
              subtitle: const Text('Jatuh tempo cicilan/utang dan batas anggaran'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AutoRemindersScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: const Text('Pengingat Pajak'),
              subtitle: const Text('Pajak kendaraan, PBB, lapor SPT, dll.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TaxRemindersScreen()),
                );
              },
            ),
            const Divider(),
            const _SectionHeader(title: 'Data'),
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('Ekspor Laporan'),
              subtitle: const Text('Ringkasan dan transaksi ke PDF atau CSV'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ExportReportScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.import_export_outlined),
              title: const Text('Export & Import Data'),
              subtitle: const Text('Backup atau pulihkan seluruh data, dengan enkripsi opsional'),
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
            const _SectionHeader(title: 'Tentang'),
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text(AppConstants.appName),
              subtitle: Text('Pencatat keuangan pribadi, 100% offline.'),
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
