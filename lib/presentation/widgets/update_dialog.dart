import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_version.dart';
import '../../core/l10n/l10n.dart';
import '../../data/update/update_checker.dart';
import '../../data/update/update_installer.dart';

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
    barrierDismissible: false,
    builder: (_) => _UpdateDialog(found),
  );
}

/// Membuang bagian otomatis GitHub dan tanda markdown dari catatan rilis.
String _changelog(String notes) => notes
    .split(RegExp(r"## What's Changed|\*\*Full Changelog"))
    .first
    .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '')
    .replaceAll(RegExp(r'^#+ ', multiLine: true), '')
    .replaceAll(RegExp(r'^[-*] ', multiLine: true), '• ')
    .replaceAll('**', '')
    .replaceAll('`', '')
    .trim();

class _UpdateDialog extends StatefulWidget {
  final AppUpdate update;

  const _UpdateDialog(this.update);

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _busy = false;
  double? _progress;
  String? _message;

  Future<void> _update() async {
    final url = widget.update.downloadUrl;
    if (!UpdateInstaller.canInstall(url)) {
      Navigator.of(context).pop();
      await launchUrl(url, mode: LaunchMode.externalApplication);
      return;
    }
    setState(() {
      _busy = true;
      _progress = 0;
      _message = tr('Mengunduh...', 'Downloading...');
    });
    try {
      final File file = await UpdateInstaller.download(url, (p) {
        if (mounted) setState(() => _progress = p);
      });
      if (!mounted) return;
      setState(() {
        _progress = null;
        _message = tr('Memasang...', 'Installing...');
      });
      final started = await UpdateInstaller.install(file);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = started
            ? tr('Sedang dipasang, Ledga akan tertutup sebentar.',
                'Installing, Ledga will close shortly.')
            : tr('Izinkan pemasangan dari Ledga, lalu tekan Update lagi.',
                'Allow installs from Ledga, then tap Update again.');
      });
    } catch (e) {
      debugPrint('Pembaruan gagal: $e');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = tr('Gagal memperbarui. Coba lagi.',
            'Update failed. Please try again.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = widget.update;
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(tr('Versi ${update.version} tersedia',
            'Version ${update.version} is available')),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Yang baru', 'What’s new'), style: text.titleSmall),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: SingleChildScrollView(
                  child: Text(_changelog(update.notes)),
                ),
              ),
              if (_message != null) ...[
                const SizedBox(height: 16),
                if (_busy) LinearProgressIndicator(value: _progress),
                const SizedBox(height: 8),
                Text(_message!, style: text.bodySmall),
              ],
            ],
          ),
        ),
        actions: _busy
            ? null
            : [
                TextButton(
                  onPressed: () {
                    UpdateChecker.skip(update.version);
                    Navigator.of(context).pop();
                  },
                  child: Text(tr('Lewati versi ini', 'Skip this version')),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(tr('Nanti', 'Later')),
                ),
                FilledButton(onPressed: _update, child: const Text('Update')),
              ],
      ),
    );
  }
}
