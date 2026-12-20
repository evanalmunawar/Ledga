import '../../../core/utils/save_file.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/detail_widgets.dart';
import '../../widgets/ledga_controls.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/report_export.dart';
import '../../../data/export/report_pdf.dart';
import '../../providers/app_lock_provider.dart';
import '../../providers/data_providers.dart';
import '../../providers/exchange_rate_provider.dart';
import '../../providers/finance_providers.dart';
import 'report_rows.dart';

enum _Period { month, year, all }

/// Mengekspor laporan ke CSV (untuk Excel/Sheets) atau PDF (untuk arsip/SPT).
class ExportReportScreen extends ConsumerStatefulWidget {
  const ExportReportScreen({super.key});

  @override
  ConsumerState<ExportReportScreen> createState() => _ExportReportScreenState();
}

class _ExportReportScreenState extends ConsumerState<ExportReportScreen> {
  _Period _period = _Period.month;
  DateTime _anchor = DateTime(DateTime.now().year, DateTime.now().month);
  bool _pdf = true;
  String _separator = ',';
  bool _includeTransactions = true;
  bool _busy = false;

  (DateTime?, DateTime?) get _range {
    switch (_period) {
      case _Period.month:
        return (
          DateTime(_anchor.year, _anchor.month),
          DateTime(_anchor.year, _anchor.month + 1),
        );
      case _Period.year:
        return (DateTime(_anchor.year), DateTime(_anchor.year + 1));
      case _Period.all:
        return (null, null);
    }
  }

  String get _label {
    switch (_period) {
      case _Period.month:
        return DateFormat('MMMM yyyy', 'id_ID').format(_anchor);
      case _Period.year:
        return 'Tahun ${_anchor.year}';
      case _Period.all:
        return 'Semua waktu';
    }
  }

  String get _fileStem {
    switch (_period) {
      case _Period.month:
        return 'Ledga-laporan-${_anchor.year}-${_anchor.month.toString().padLeft(2, '0')}';
      case _Period.year:
        return 'Ledga-laporan-${_anchor.year}';
      case _Period.all:
        return 'Ledga-laporan-semua';
    }
  }

  void _shift(int delta) {
    setState(() {
      _anchor = _period == _Period.year
          ? DateTime(_anchor.year + delta, _anchor.month)
          : DateTime(_anchor.year, _anchor.month + delta);
    });
  }

  List<ReportRow> _rows() {
    final (from, to) = _range;
    return buildReportRows(
      transactions: ref.read(transactionsStreamProvider).value ?? [],
      accounts: ref.read(accountsStreamProvider).value ?? [],
      categories: [
        ...ref.read(expenseCategoriesProvider).value ?? [],
        ...ref.read(incomeCategoriesProvider).value ?? [],
      ],
      details: ref.read(transactionDetailsMapProvider),
      debtTransactionIds: ref.read(debtTransactionIdsProvider),
      usdToIdrRate: ref.read(exchangeRateProvider).rate,
      from: from,
      to: to,
    );
  }

  Future<void> _export() async {
    final rows = _rows();
    if (rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada transaksi di periode ini.')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final Uint8List bytes;
      final String fileName;
      if (_pdf) {
        bytes = await buildReportPdf(
          periodLabel: _label,
          rows: rows,
          summary: summarizeRows(rows),
          includeTransactions: _includeTransactions,
        );
        fileName = '$_fileStem.pdf';
      } else {
        // BOM supaya Excel membaca UTF-8 (huruf non-ASCII tidak rusak).
        bytes = Uint8List.fromList(utf8.encode('\uFEFF${buildCsv(rows, separator: _separator)}'));
        fileName = '$_fileStem.csv';
      }

      final path = await ref.read(appLockProvider.notifier).runWithoutLock(
            () => FilePicker.platform.saveFile(
              dialogTitle: 'Simpan laporan',
              fileName: fileName,
              type: FileType.any,
              bytes: bytes,
            ),
          );
      await writeIfDesktop(path, bytes);
      if (!mounted) return;
      if (path != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Laporan disimpan: $fileName')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat laporan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Ikut diperbarui jika data berubah selagi layar ini terbuka.
    ref.watch(transactionsStreamProvider);
    final rows = _rows();
    final summary = summarizeRows(rows);

    return Scaffold(
      appBar: AppBar(title: const Text('Ekspor Laporan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<_Period>(
            segments: const [
              ButtonSegment(value: _Period.month, label: Text('Bulanan')),
              ButtonSegment(value: _Period.year, label: Text('Tahunan')),
              ButtonSegment(value: _Period.all, label: Text('Semua')),
            ],
            selected: {_period},
            onSelectionChanged: (s) => setState(() => _period = s.first),
          ),
          if (_period != _Period.all)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton.filledTonal(
                    style: IconButton.styleFrom(
                        backgroundColor:
                            Theme.of(context).colorScheme.surfaceContainer),
                    onPressed: () => _shift(-1),
                    icon: const Icon(Icons.chevron_left_rounded)),
                Text(_label, style: Theme.of(context).textTheme.titleMedium),
                IconButton.filledTonal(
                    style: IconButton.styleFrom(
                        backgroundColor:
                            Theme.of(context).colorScheme.surfaceContainer),
                    onPressed: () => _shift(1),
                    icon: const Icon(Icons.chevron_right_rounded)),
              ],
            )
          else
            const SizedBox(height: 12),
          InfoPanel(
            children: [
              InfoRow(label: 'Jumlah transaksi', value: '${rows.length}'),
              InfoRow(
                  label: 'Pemasukan',
                  value: CurrencyFormatter.format(summary.income),
                  valueColor: context.ledga.income),
              InfoRow(
                  label: 'Pengeluaran',
                  value: CurrencyFormatter.format(summary.expense),
                  valueColor: context.ledga.expense),
              InfoRow(
                  label: 'Selisih',
                  value: CurrencyFormatter.format(summary.net)),
            ],
          ),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                  value: true,
                  icon: Icon(Icons.picture_as_pdf_outlined),
                  label: Text('PDF')),
              ButtonSegment(
                  value: false,
                  icon: Icon(Icons.table_chart_outlined),
                  label: Text('CSV')),
            ],
            selected: {_pdf},
            onSelectionChanged: (s) => setState(() => _pdf = s.first),
          ),
          const SizedBox(height: 12),
          if (_pdf)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sertakan daftar transaksi'),
              subtitle: const Text('Matikan untuk PDF ringkasan saja (lebih singkat)'),
              value: _includeTransactions,
              onChanged: (v) => setState(() => _includeTransactions = v),
            )
          else ...[
            LedgaSelect<String>(
              value: _separator,
              decoration: const InputDecoration(
                labelText: 'Pemisah kolom',
                helperText: 'Pilih titik koma jika Excel membuka semuanya dalam satu kolom',
                helperMaxLines: 2,
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: ',', child: Text('Koma (,)')),
                DropdownMenuItem(value: ';', child: Text('Titik koma (;)')),
              ],
              onChanged: (v) => setState(() => _separator = v ?? ','),
            ),
            const SizedBox(height: 8),
            Text(
              'CSV memuat seluruh transaksi di periode (termasuk transfer), lengkap '
              'dengan detail tambahan seperti judul, merchant, dan nomor referensi.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : _export,
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined),
            label: Text(_pdf ? 'Ekspor PDF' : 'Ekspor CSV'),
          ),
          const SizedBox(height: 12),
          Text(
            'Ringkasan tidak menghitung transfer antar akun dan transaksi dari '
            'utang/piutang, sama seperti layar Laporan. File disimpan ke lokasi '
            'yang kamu pilih dan tidak dikirim ke mana pun.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
