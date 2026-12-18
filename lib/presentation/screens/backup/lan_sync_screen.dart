import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/sync/lan_sync.dart';
import '../../providers/repository_providers.dart';

class LanSyncScreen extends ConsumerStatefulWidget {
  const LanSyncScreen({super.key});

  @override
  ConsumerState<LanSyncScreen> createState() => _LanSyncScreenState();
}

class _LanSyncScreenState extends ConsumerState<LanSyncScreen> {
  final _host = TextEditingController();
  final _code = TextEditingController();
  HttpServer? _server;
  String _info = '';
  bool _busy = false;

  @override
  void dispose() {
    _server?.close(force: true);
    _host.dispose();
    _code.dispose();
    super.dispose();
  }

  void _show(String text) {
    if (mounted) setState(() => _info = text);
  }

  Future<bool> _confirm(String text) async {
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Timpa data perangkat ini?'),
        content: Text(text),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Timpa')),
        ],
      ),
    );
    return ok ?? false;
  }

  void _afterImport(String message) {
    ref.read(reminderCoordinatorProvider).reschedule();
    _server = null;
    _show(message);
  }

  Future<void> _receive() async {
    try {
      await _server?.close(force: true);
      final code = LanSync.newCode();
      _server = await LanSync.receive(
        repo: ref.read(backupRepositoryProvider),
        code: code,
        confirm: () => _confirm('Semua data di perangkat ini akan diganti '
            'dengan data kiriman.'),
        onDone: _afterImport,
      );
      final ips = await LanSync.addresses();
      _show('Di perangkat pengirim, isi:\n\n'
          'Alamat: ${ips.join(' atau ')}\nKode: $code\n\n'
          'Biarkan layar ini terbuka.');
    } catch (e) {
      _show('Tidak bisa membuka penerima: $e');
    }
  }

  Future<void> _send() async {
    final host = _host.text.trim();
    final code = _code.text.trim().toUpperCase();
    if (host.isEmpty || code.isEmpty) {
      return _show('Isi alamat IP dan kode dulu.');
    }
    if (InternetAddress.tryParse(host) == null) {
      return _show('Alamat IP tidak valid. Contoh: 192.168.1.10');
    }
    if (code.length != 8) return _show('Kode harus 8 karakter.');
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _info = 'Mengirim... di penerima, pilih "Timpa" saat ditanya.';
    });
    try {
      await LanSync.send(ref.read(backupRepositoryProvider), host, code);
      _show('Terkirim.');
    } on SocketException {
      _show('Tidak bisa terhubung. Cek alamat IP, WiFi, dan pastikan '
          'penerima sedang menunggu.');
    } on TimeoutException {
      _show('Waktu habis menunggu penerima.');
    } catch (e) {
      _show('Gagal mengirim: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final file = await LanSync.safetyFile();
    if (!await file.exists()) return _show('Belum ada cadangan.');
    if (!await _confirm('Data akan dikembalikan ke kondisi sebelum menerima '
        'kiriman terakhir.')) {
      return;
    }
    try {
      await ref.read(backupRepositoryProvider).importPlain(file.path);
      _afterImport('Data sudah dikembalikan.');
    } catch (e) {
      _show('Gagal: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sinkron WiFi')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Kedua perangkat harus di jaringan yang sama. Data di '
            'penerima akan diganti seluruhnya, bukan digabung.'),
        const SizedBox(height: 16),
        OutlinedButton(
            onPressed: _busy ? null : _receive,
            child: const Text('Terima data di perangkat ini')),
        const Divider(height: 32),
        TextField(
            controller: _host,
            decoration:
                const InputDecoration(labelText: 'Alamat IP penerima')),
        const SizedBox(height: 12),
        TextField(
            controller: _code,
            decoration: const InputDecoration(labelText: 'Kode')),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: _busy ? null : _send,
            child: const Text('Kirim data perangkat ini')),
        const SizedBox(height: 16),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Center(child: CircularProgressIndicator()),
          ),
        SelectableText(_info),
        TextButton(
            onPressed: _restore,
            child: const Text('Kembalikan data sebelum sinkron')),
      ]),
    );
  }
}
