import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../data/repositories/exchange_rate_repository.dart';
import '../../providers/exchange_rate_provider.dart';

/// Layar pengaturan kurs USD -> IDR: pilih mode manual atau otomatis,
/// isi kurs manual, atau lihat & refresh kurs otomatis.
class ExchangeRateScreen extends ConsumerStatefulWidget {
  const ExchangeRateScreen({super.key});

  @override
  ConsumerState<ExchangeRateScreen> createState() => _ExchangeRateScreenState();
}

class _ExchangeRateScreenState extends ConsumerState<ExchangeRateScreen> {
  final _manualRateController = TextEditingController();
  bool _isRefreshing = false;

  @override
  void dispose() {
    _manualRateController.dispose();
    super.dispose();
  }

  Future<void> _saveManualRate() async {
    final rate = double.tryParse(_manualRateController.text.replaceAll(',', '.'));
    if (rate == null || rate <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan kurs yang valid')),
      );
      return;
    }
    await ref.read(exchangeRateProvider.notifier).setManualRate(rate);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kurs manual disimpan')),
      );
    }
  }

  Future<void> _refreshNow() async {
    setState(() => _isRefreshing = true);
    final result = await ref.read(exchangeRateProvider.notifier).forceRefresh();
    if (!mounted) return;
    setState(() => _isRefreshing = false);

    final message = switch (result.status) {
      ExchangeRateRefreshStatus.success => 'Kurs berhasil diperbarui.',
      ExchangeRateRefreshStatus.failedNoInternet =>
        'Tidak ada koneksi internet. Memakai kurs tersimpan terakhir.',
      ExchangeRateRefreshStatus.failedOther =>
        'Gagal mengambil kurs terbaru. Memakai kurs tersimpan terakhir.',
      ExchangeRateRefreshStatus.skippedNotStale => 'Kurs masih yang terbaru.',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(exchangeRateProvider);
    final isManual = state.mode == ExchangeRateMode.manual;

    return Scaffold(
      appBar: AppBar(title: const Text('Kurs USD ke IDR')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Kurs saat ini', style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 4),
                    Text(
                      state.rate != null
                          ? '1 USD = ${CurrencyFormatter.format(state.rate!, currencyCode: 'IDR')}'
                          : 'Belum ada kurs tersimpan',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    if (!isManual && state.lastUpdated != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Terakhir diperbarui: '
                        '${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(state.lastUpdated!)}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            SegmentedButton<ExchangeRateMode>(
              segments: const [
                ButtonSegment(
                  value: ExchangeRateMode.automatic,
                  label: Text('Otomatis'),
                  icon: Icon(Icons.wifi),
                ),
                ButtonSegment(
                  value: ExchangeRateMode.manual,
                  label: Text('Manual'),
                  icon: Icon(Icons.edit_outlined),
                ),
              ],
              selected: {state.mode},
              onSelectionChanged: (selection) {
                ref.read(exchangeRateProvider.notifier).setMode(selection.first);
              },
            ),
            const SizedBox(height: 16),

            if (isManual) ...[
              Text(
                'Isi kurs sendiri. Nilai ini tidak akan pernah berubah '
                'otomatis sampai kamu menggantinya lagi di sini.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _manualRateController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Kurs 1 USD dalam IDR',
                        hintText: 'Mis. 15800',
                        prefixText: 'Rp ',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: _saveManualRate,
                    child: const Text('Simpan'),
                  ),
                ],
              ),
            ] else ...[
              Text(
                'Kurs diambil otomatis saat online, lalu disimpan untuk '
                'dipakai saat offline. Diperiksa ulang otomatis setiap '
                'aplikasi dibuka jika sudah lebih dari 6 jam.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isRefreshing ? null : _refreshNow,
                  icon: _isRefreshing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                  label: const Text('Refresh Sekarang'),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Data kurs disediakan oleh ExchangeRate-API '
                '(exchangerate-api.com), gratis dan tanpa biaya.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                      fontStyle: FontStyle.italic,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
