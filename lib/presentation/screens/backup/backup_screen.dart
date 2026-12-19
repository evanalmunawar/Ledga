import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'export_data_sheet.dart';
import 'import_data_sheet.dart';

/// Layar utama untuk fitur Export & Import Data, diakses dari Pengaturan.
class BackupScreen extends StatelessWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Export & Import Data'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Theme.of(context).colorScheme.outline),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Backup berisi seluruh data Ledga-mu: dompet, transaksi, '
                        'kategori, dan data investasi. Simpan file backup di tempat '
                        'aman (Google Drive, email ke diri sendiri, dll).',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            _ActionCard(
              icon: Icons.upload_outlined,
              iconColor: Theme.of(context).colorScheme.primary,
              title: 'Export Data',
              subtitle: 'Simpan seluruh data ke sebuah file backup',
              onTap: () => showExportDataSheet(context),
            ),
            const SizedBox(height: 12),
            _ActionCard(
              icon: Icons.download_outlined,
              iconColor: context.ledga.income,
              title: 'Import Data',
              subtitle: 'Pulihkan data dari file backup (akan mengganti semua data saat ini)',
              onTap: () => showImportDataSheet(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.15),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: iconColor),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}
