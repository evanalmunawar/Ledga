import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../providers/net_worth_providers.dart';

/// Perkiraan zakat mal: nisab 85 gram emas, tarif 2,5%.
class ZakatScreen extends ConsumerStatefulWidget {
  const ZakatScreen({super.key});

  @override
  ConsumerState<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends ConsumerState<ZakatScreen> {
  double _goldPrice = 0;
  double? _manualWealth;

  double _parse(String v) =>
      double.tryParse(v.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  @override
  Widget build(BuildContext context) {
    final net = ref.watch(netWorthProvider);
    final wealth = _manualWealth ?? net.net;
    final nisab = _goldPrice * 85;
    final wajib = nisab > 0 && wealth >= nisab;
    String money(double v) =>
        CurrencyFormatter.format(v, currencyCode: 'IDR');
    return Scaffold(
      appBar: AppBar(title: const Text('Zakat mal')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('Kekayaan bersih tercatat: ${money(net.net)}'),
        TextField(
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
              labelText: 'Harta kena zakat (kosongkan = sesuai catatan)'),
          onChanged: (v) => setState(
              () => _manualWealth = v.trim().isEmpty ? null : _parse(v)),
        ),
        const SizedBox(height: 12),
        TextField(
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Harga emas per gram'),
          onChanged: (v) => setState(() => _goldPrice = _parse(v)),
        ),
        const SizedBox(height: 16),
        if (nisab > 0) ...[
          Text('Nisab: ${money(nisab)}'),
          Text(
            wajib
                ? 'Zakat (2,5%): ${money(wealth * 0.025)}'
                : 'Belum mencapai nisab',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ],
        const SizedBox(height: 16),
        const Text('Perkiraan saja. Zakat mal berlaku setelah harta mencapai '
            'haul (1 tahun hijriah). Cara menghitung piutang, utang, dan '
            'investasi bisa berbeda, jadi cek ke BAZNAS atau ustaz.'),
      ]),
    );
  }
}
