import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_version.dart';
import '../../core/l10n/l10n.dart';
import '../../data/update/update_checker.dart';

/// Memeriksa pembaruan lalu menampilkan pop-up bila ada. Pemeriksaan otomatis
/// ([manual] false) diam saja bila gagal, offline, atau versinya dilewati.
Future<void> checkForUpdate(BuildContext context, {bool manual = false}) async {
  if (!UpdateChecker.enabled) return;
  if (!manual && !await UpdateChecker.autoCheck()) return;

  void message(String text) {
    if (!manual || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  final AppUpdate? update;
  try {
    update = await UpdateChecker.check();
  } catch (_) {
    message(tr('Gagal memeriksa. Cek koneksi internet.',
        'Check failed. Check your internet connection.'));
    return;
  }
  if (update == null) {
    message(tr('Ledga sudah versi terbaru.', 'Ledga is up to date.'));
    return;
  }
  if (!manual && await UpdateChecker.isSkipped(update.version)) return;
  if (!context.mounted) return;

  final found = update;
  await showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(tr('Versi ${found.version} tersedia',
          'Version ${found.version} is available')),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 320),
        child: SingleChildScrollView(
          child: Text(
            '${tr('Versimu sekarang $appVersion.', 'You have $appVersion.')}'
            '\n\n${found.notes.replaceAll(RegExp(r'^#+ ', multiLine: true), '')}',
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            UpdateChecker.skip(found.version);
            Navigator.of(dialog).pop();
          },
          child: Text(tr('Lewati versi ini', 'Skip this version')),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: Text(tr('Nanti', 'Later')),
        ),
        FilledButton(
          onPressed: () async {
            Navigator.of(dialog).pop();
            await launchUrl(found.downloadUrl,
                mode: LaunchMode.externalApplication);
          },
          child: Text(tr('Unduh', 'Download')),
        ),
      ],
    ),
  );
}
