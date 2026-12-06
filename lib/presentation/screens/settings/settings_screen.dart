import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../providers/theme_provider.dart';
import '../backup/backup_screen.dart';
import 'manage_categories_screen.dart';

/// Layar pengaturan: tema aplikasi, kurs mata uang manual, dan info lainnya.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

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
            const Divider(),
            const _SectionHeader(title: 'Mata uang'),
            ListTile(
              leading: const Icon(Icons.currency_exchange_outlined),
              title: const Text('Kurs USD ke IDR'),
              subtitle: const Text('Atur kurs manual karena aplikasi offline'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                // TODO: Buka dialog/form untuk atur kurs manual.
              },
            ),
            const Divider(),
            const _SectionHeader(title: 'Data'),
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
