import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../data/backup/receipt_store.dart';

/// Foto struk pada layar detail transaksi.
class ReceiptSection extends StatefulWidget {
  final String txId;
  const ReceiptSection({super.key, required this.txId});

  @override
  State<ReceiptSection> createState() => _ReceiptSectionState();
}

class _ReceiptSectionState extends State<ReceiptSection> {
  File? _file;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final f = await ReceiptStore.file(widget.txId);
    final exists = await f.exists();
    if (mounted) setState(() => _file = exists ? f : null);
  }

  Future<void> _pick() async {
    final result = await FilePicker.platform
        .pickFiles(type: FileType.image, withData: true);
    final bytes = result?.files.single.bytes;
    if (bytes == null) return;
    final f = await ReceiptStore.file(widget.txId);
    await f.writeAsBytes(bytes);
    await FileImage(f).evict();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final f = _file;
    if (f == null) {
      return TextButton.icon(
        onPressed: _pick,
        icon: const Icon(Icons.receipt_long_outlined),
        label: const Text('Tambah foto struk'),
      );
    }
    return Column(children: [
      GestureDetector(
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) => Dialog(child: InteractiveViewer(child: Image.file(f))),
        ),
        child: Image.file(f, height: 160, fit: BoxFit.contain),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        TextButton(onPressed: _pick, child: const Text('Ganti')),
        TextButton(
          onPressed: () async {
            await f.delete();
            await _load();
          },
          child: const Text('Hapus foto'),
        ),
      ]),
    ]);
  }
}
