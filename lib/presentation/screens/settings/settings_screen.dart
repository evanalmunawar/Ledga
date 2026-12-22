import 'package:flutter/material.dart';
import '../../providers/finance_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_version.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/ledga_icons.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/repositories/exchange_rate_repository.dart';
import '../../providers/ai_providers.dart';
import '../../providers/app_lock_provider.dart';
import '../../providers/exchange_rate_provider.dart';
import '../../providers/theme_provider.dart';
import '../../../data/update/update_checker.dart';
import '../../widgets/update_dialog.dart';
import '../../widgets/ledga_controls.dart';
import '../../widgets/ledga_tile.dart';
import '../ai/ai_settings_screen.dart';
import '../backup/auto_backup_screen.dart';
import '../backup/backup_screen.dart';
import '../backup/lan_sync_screen.dart';
import '../exchange_rate/exchange_rate_screen.dart';
import '../export/export_report_screen.dart';
import '../reminders/auto_reminders_screen.dart';
import '../reminders/backup_reminder_screen.dart';
import '../reminders/tax_reminders_screen.dart';
import '../security/app_lock_settings_screen.dart';
import 'manage_categories_screen.dart';

/// Layar pengaturan: ringkasan status di atas, pilihan tema bergambar, lalu
/// kelompok Keuangan, Keamanan, Pengingat, dan Data. Fitur harian (anggaran,
/// target, utang, alat) ada di tab Lainnya.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final exchangeRate = ref.watch(exchangeRateProvider);
    final lock = ref.watch(appLockProvider);
    final ai = ref.watch(aiConfigProvider);
    final lastBackup = ref.watch(reminderConfigProvider).value?.lastBackupAt;
    final scheme = Theme.of(context).colorScheme;
    final l = context.ledga;

    void open(Widget screen) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    void setTheme(ThemeMode m) =>
        ref.read(themeModeProvider.notifier).setThemeMode(m);

    final themeLabel = switch (themeMode) {
      ThemeMode.system => tr('Tema sistem', 'System theme'),
      ThemeMode.light => tr('Tema terang', 'Light theme'),
      ThemeMode.dark => tr('Tema gelap', 'Dark theme'),
    };
    String backupLabel() {
      if (lastBackup == null) {
        return tr('Belum pernah backup', 'No backup yet');
      }
      final days = DateTime.now().difference(lastBackup).inDays;
      if (days <= 0) return tr('Backup hari ini', 'Backed up today');
      if (days == 1) return tr('Backup kemarin', 'Backed up yesterday');
      return tr('Backup $days hari lalu', 'Backed up $days days ago');
    }

    final langLabel = switch (L10n.choice) {
      'id' => 'Indonesia',
      'en' => 'English',
      _ => tr('Bahasa otomatis', 'Automatic language'),
    };

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: [
            Row(
              children: [
                // Tombol kembali hanya ada bila layar ini dibuka dari layar lain
                // (mis. dari Lainnya); di desktop ia adalah tujuan utama.
                if (Navigator.of(context).canPop()) ...[
                  HoverSurface(
                    radius: 16,
                    color: scheme.surfaceContainer,
                    onTap: () => Navigator.of(context).maybePop(),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: Icon(Icons.arrow_back_rounded,
                            color: scheme.onSurface),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                Text(
                  tr('Pengaturan', 'Settings'),
                  style: Theme.of(context)
                      .textTheme
                      .headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: l.hero,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(36),
                  topRight: Radius.circular(36),
                  bottomRight: Radius.circular(36),
                  bottomLeft: Radius.circular(12),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                              color: Colors.white.withOpacity(0.25), width: 2),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.asset('assets/icon/logo_mark.png'),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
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
                            Text(
                              tr('100% offline · data tersimpan di perangkatmu',
                                  '100% offline · data stays on your device'),
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _StatusChip(
                        markup: LedgaIcons.lock,
                        text: lock.enabled
                            ? tr('PIN aktif', 'PIN on')
                            : tr('PIN mati', 'PIN off'),
                      ),
                      _StatusChip(markup: LedgaIcons.cloud, text: backupLabel()),
                      _StatusChip(markup: LedgaIcons.category, text: themeLabel),
                      _StatusChip(markup: LedgaIcons.globe, text: langLabel),
                    ],
                  ),
                ],
              ),
            ),
            _Section(
              title: tr('Tampilan', 'Appearance'),
              tone: TileColors.primary(context).fg,
              radius: const BorderRadius.only(
                topLeft: Radius.circular(32),
                topRight: Radius.circular(32),
                bottomRight: Radius.circular(32),
                bottomLeft: Radius.circular(12),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ThemeCard(
                          label: tr('Sistem', 'System'),
                          mode: ThemeMode.system,
                          selected: themeMode == ThemeMode.system,
                          onTap: () => setTheme(ThemeMode.system),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ThemeCard(
                          label: tr('Terang', 'Light'),
                          mode: ThemeMode.light,
                          selected: themeMode == ThemeMode.light,
                          onTap: () => setTheme(ThemeMode.light),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ThemeCard(
                          label: tr('Gelap', 'Dark'),
                          mode: ThemeMode.dark,
                          selected: themeMode == ThemeMode.dark,
                          onTap: () => setTheme(ThemeMode.dark),
                        ),
                      ),
                    ],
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
                          value: 'auto',
                          child: Text(tr('Otomatis', 'Automatic'))),
                      const DropdownMenuItem(
                          value: 'id', child: Text('Indonesia')),
                      const DropdownMenuItem(value: 'en', child: Text('English')),
                    ],
                    onChanged: (v) => L10n.set(v ?? 'auto'),
                  ),
                ),
              ],
            ),
            _Section(
              title: tr('Keuangan', 'Finance'),
              tone: TileColors.sun(context).fg,
              radius: const BorderRadius.only(
                topLeft: Radius.circular(32),
                topRight: Radius.circular(32),
                bottomRight: Radius.circular(12),
                bottomLeft: Radius.circular(32),
              ),
              children: [
                _SettingsRow(
                  icon: LedgaIcons.category,
                  title: tr('Kelola kategori', 'Manage categories'),
                  subtitle: tr('Tambah, ubah, atau hapus kategori transaksi',
                      'Add, edit, or delete transaction categories'),
                  onTap: () => open(const ManageCategoriesScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.dollar,
                  title: tr('Kurs USD ke IDR', 'USD to IDR rate'),
                  subtitle: exchangeRate.rate != null
                      ? '1 USD = ${CurrencyFormatter.format(exchangeRate.rate!, currencyCode: 'IDR')} '
                          '(${exchangeRate.mode == ExchangeRateMode.manual ? tr('Manual', 'Manual') : tr('Otomatis', 'Automatic')})'
                      : tr('Belum diatur', 'Not set'),
                  tone: 1,
                  onTap: () => open(const ExchangeRateScreen()),
                ),
              ],
            ),
            _Section(
              title: tr('Keamanan', 'Security'),
              tone: l.expense,
              radius: const BorderRadius.only(
                topLeft: Radius.circular(32),
                topRight: Radius.circular(12),
                bottomRight: Radius.circular(32),
                bottomLeft: Radius.circular(32),
              ),
              children: [
                _SettingsRow(
                  icon: LedgaIcons.lock,
                  title: tr('Kunci aplikasi', 'App lock'),
                  subtitle: lock.enabled
                      ? 'PIN${lock.biometricEnabled ? ' + ${tr('biometrik', 'biometrics')}' : ''}'
                      : tr('PIN atau sidik jari saat membuka aplikasi',
                          'PIN or fingerprint when opening the app'),
                  trailing: _StateBadge(
                    on: lock.enabled,
                    text: lock.enabled ? tr('Aktif', 'On') : tr('Mati', 'Off'),
                  ),
                  onTap: () => open(const AppLockSettingsScreen()),
                ),
              ],
            ),
            _Section(
              title: tr('Pengingat', 'Reminders'),
              tone: TileColors.lilac(context).fg,
              radius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(32),
                bottomRight: Radius.circular(32),
                bottomLeft: Radius.circular(32),
              ),
              children: [
                _SettingsRow(
                  icon: LedgaIcons.cloud,
                  title: tr('Pengingat backup', 'Backup reminder'),
                  subtitle: tr('Notifikasi agar tidak lupa membackup data',
                      'Notification so you don’t forget to back up'),
                  onTap: () => open(const BackupReminderScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.calendarCheck,
                  title: tr('Cicilan & anggaran', 'Installments & budgets'),
                  subtitle: tr('Jatuh tempo cicilan/utang dan batas anggaran',
                      'Due dates and budget limits'),
                  tone: 1,
                  onTap: () => open(const AutoRemindersScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.bell,
                  title: tr('Pengingat pajak', 'Tax reminders'),
                  subtitle: tr('Pajak kendaraan, PBB, lapor SPT, dll.',
                      'Vehicle tax, property tax, annual filing, etc.'),
                  tone: 2,
                  onTap: () => open(const TaxRemindersScreen()),
                ),
              ],
            ),
            _Section(
              title: tr('Asisten AI', 'AI assistant'),
              tone: TileColors.sun(context).fg,
              radius: const BorderRadius.only(
                topLeft: Radius.circular(32),
                topRight: Radius.circular(12),
                bottomRight: Radius.circular(32),
                bottomLeft: Radius.circular(32),
              ),
              children: [
                _SettingsRow(
                  icon: LedgaIcons.sparkle,
                  title: tr('Asisten AI', 'AI assistant'),
                  subtitle: ai.hasKey
                      ? '${ai.preset.label} · ${ai.model}'
                      : tr('Pakai API key milikmu sendiri',
                          'Use your own API key'),
                  tone: 1,
                  trailing: _StateBadge(
                    on: ai.hasKey,
                    text: ai.hasKey ? tr('Aktif', 'On') : tr('Belum diatur', 'Not set'),
                  ),
                  onTap: () => open(const AiSettingsScreen()),
                ),
              ],
            ),
            _Section(
              title: tr('Data', 'Data'),
              tone: TileColors.primary(context).fg,
              radius: const BorderRadius.only(
                topLeft: Radius.circular(32),
                topRight: Radius.circular(32),
                bottomRight: Radius.circular(32),
                bottomLeft: Radius.circular(12),
              ),
              children: [
                _SettingsRow(
                  icon: LedgaIcons.doc,
                  title: tr('Ekspor laporan', 'Export report'),
                  subtitle: tr('Ringkasan dan transaksi ke PDF atau CSV',
                      'Summary and transactions to PDF or CSV'),
                  onTap: () => open(const ExportReportScreen()),
                ),
                _SettingsRow(
                  icon: LedgaIcons.download,
                  title: tr('Export & import data', 'Export & import data'),
                  subtitle: tr(
                      'Backup atau pulihkan seluruh data, dengan enkripsi opsional',
                      'Back up or restore all data, with optional encryption'),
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
                  subtitle: tr('Pindahkan data antar perangkat',
                      'Move data between devices'),
                  onTap: () => open(const LanSyncScreen()),
                ),
              ],
            ),
            if (UpdateChecker.enabled)
              _Section(
                title: tr('Pembaruan', 'Updates'),
                tone: TileColors.lilac(context).fg,
                radius: const BorderRadius.all(Radius.circular(32)),
                children: [
                  _SettingsRow(
                    icon: LedgaIcons.download,
                    title: tr('Periksa pembaruan', 'Check for updates'),
                    subtitle: tr('Versi terpasang $appVersion',
                        'Installed version $appVersion'),
                    onTap: () => checkForUpdate(context, manual: true),
                  ),
                  const _AutoUpdateRow(),
                ],
              ),
            const SizedBox(height: 28),
            Center(
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset('assets/icon/logo_mark.png',
                        width: 48, height: 48),
                  ),
                  const SizedBox(height: 8),
                  Text('Ledga $appVersion',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(
                    tr('Catat uangmu, tenang.', 'Track your money, calmly.'),
                    style: TextStyle(
                        fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AutoUpdateRow extends StatefulWidget {
  const _AutoUpdateRow();

  @override
  State<_AutoUpdateRow> createState() => _AutoUpdateRowState();
}

class _AutoUpdateRowState extends State<_AutoUpdateRow> {
  bool _on = true;

  @override
  void initState() {
    super.initState();
    UpdateChecker.autoCheck().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    return _SettingsRow(
      icon: LedgaIcons.bell,
      title: tr('Periksa otomatis', 'Check automatically'),
      subtitle: tr('Menghubungi GitHub saat aplikasi dibuka',
          'Contacts GitHub when the app opens'),
      tone: 1,
      trailing: Switch(
        value: _on,
        onChanged: (v) {
          setState(() => _on = v);
          UpdateChecker.setAutoCheck(v);
        },
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String markup;
  final String text;

  const _StatusChip({required this.markup, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LedgaIcon(markup, size: 16, color: AppColors.sun),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StateBadge extends StatelessWidget {
  final bool on;
  final String text;

  const _StateBadge({required this.on, required this.text});

  @override
  Widget build(BuildContext context) {
    final l = context.ledga;
    final s = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: on ? l.incomeSoft : s.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: on ? l.income : s.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Kartu pilihan tema dengan pratinjau mini; yang aktif diberi cincin dan centang.
class _ThemeCard extends StatelessWidget {
  final String label;
  final ThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeCard({
    required this.label,
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  static const _lightBg = Color(0xFFF2F5F1);
  static const _darkBg = Color(0xFF0C1F21);

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final BoxDecoration preview = switch (mode) {
      ThemeMode.light => BoxDecoration(color: _lightBg),
      ThemeMode.dark => BoxDecoration(color: _darkBg),
      ThemeMode.system => const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: [0.5, 0.5],
            colors: [_lightBg, _darkBg],
          ),
        ),
    };
    final barColor = mode == ThemeMode.dark
        ? const Color(0x66FFFFFF)
        : const Color(0x558096A0);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 84,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? s.primary : Colors.transparent,
                  width: 2,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: DecoratedBox(
                  decoration: preview,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 12,
                        right: 12,
                        top: 14,
                        height: 18,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xE60A7F78),
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        top: 42,
                        width: 34,
                        height: 8,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                              color: barColor,
                              borderRadius: BorderRadius.circular(4)),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        top: 58,
                        width: 52,
                        height: 8,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                              color: barColor,
                              borderRadius: BorderRadius.circular(4)),
                        ),
                      ),
                      if (selected)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                                color: s.primary, shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: LedgaIcon(LedgaIcons.check,
                                size: 12, color: s.onPrimary),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? s.primary : s.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu kelompok pengaturan: judul dengan penanda warna di atas, lalu panel
/// bersudut tidak seragam berisi baris-baris yang dipisah garis tipis.
class _Section extends StatelessWidget {
  final String title;
  final Color tone;
  final BorderRadius radius;
  final List<Widget> children;

  const _Section({
    required this.title,
    required this.tone,
    required this.radius,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0 &&
          (children[i] is _SettingsRow || children[i] is _AutoUpdateRow)) {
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
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                      color: tone, borderRadius: BorderRadius.circular(4)),
                ),
                const SizedBox(width: 8),
                Text(title, style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: radius,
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
