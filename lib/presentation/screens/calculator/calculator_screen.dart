import 'package:fl_chart/fl_chart.dart';
import '../../widgets/ledga_controls.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/calculator_math.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/interest_math.dart';

/// Kalkulator keuangan: proyeksi investasi, bunga tabungan/deposito, pajak.
/// Hanya menghitung; tidak menyimpan atau mengubah data apa pun.
class CalculatorScreen extends StatelessWidget {
  const CalculatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Kalkulator'),
          bottom: const TabBar(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              tabs: [
            Tab(text: 'Investasi'),
            Tab(text: 'Bunga'),
            Tab(text: 'Pajak'),
          ]),
        ),
        body: const TabBarView(children: [
          _InvestmentTab(),
          _SavingsTab(),
          _TaxTab(),
        ]),
      ),
    );
  }
}

double? _num(TextEditingController c) =>
    double.tryParse(c.text.trim().replaceAll(',', '.'));

String _rp(double v) => CurrencyFormatter.format(v);

Widget _field(
  TextEditingController c,
  String label, {
  String? prefix,
  String? suffix,
  String? helper,
  required VoidCallback onChanged,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => onChanged(),
      decoration: InputDecoration(
        labelText: label,
        prefixText: prefix,
        suffixText: suffix,
        helperText: helper,
        helperMaxLines: 3,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}

Widget _row(String label, String value, {bool bold = false, Color? color}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: Text(label)),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: color,
          ),
        ),
      ],
    ),
  );
}

Widget _resultCard(BuildContext context, List<Widget> children) {
  return Container(
    margin: const EdgeInsets.only(top: 4),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.6),
      borderRadius: BorderRadius.circular(28),
    ),
    child: Column(children: children),
  );
}

Widget _note(BuildContext context, String text) {
  return Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.outline,
          ),
    ),
  );
}

// ---------------------------------------------------------------- Investasi

class _InvestmentTab extends StatefulWidget {
  const _InvestmentTab();

  @override
  State<_InvestmentTab> createState() => _InvestmentTabState();
}

class _InvestmentTabState extends State<_InvestmentTab> {
  final _initial = TextEditingController();
  final _monthly = TextEditingController();
  final _return = TextEditingController(text: '10');
  final _years = TextEditingController(text: '10');
  final _inflation = TextEditingController();
  final _tax = TextEditingController();

  @override
  void dispose() {
    for (final c in [_initial, _monthly, _return, _years, _inflation, _tax]) {
      c.dispose();
    }
    super.dispose();
  }

  void _refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final years = _num(_years)?.round();
    final rate = _num(_return);
    final initial = _num(_initial) ?? 0;
    final monthly = _num(_monthly) ?? 0;
    ProjectionResult? result;
    if (years != null &&
        years > 0 &&
        years <= 60 &&
        rate != null &&
        rate > -100 &&
        (initial > 0 || monthly > 0)) {
      result = projectInvestment(
        initial: initial,
        monthly: monthly,
        annualReturnPercent: rate,
        years: years,
        inflationPercent: _num(_inflation) ?? 0,
        taxOnGainPercent: _num(_tax) ?? 0,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _field(_initial, 'Modal awal', prefix: 'Rp ', onChanged: _refresh),
        _field(_monthly, 'Setoran per bulan', prefix: 'Rp ', onChanged: _refresh),
        Row(
          children: [
            Expanded(
              child: _field(_return, 'Imbal hasil per tahun',
                  suffix: '%', onChanged: _refresh),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _field(_years, 'Lama', suffix: 'tahun', onChanged: _refresh),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _field(_inflation, 'Inflasi (opsional)',
                  suffix: '%', onChanged: _refresh),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _field(_tax, 'Pajak keuntungan (opsional)',
                  suffix: '%', onChanged: _refresh),
            ),
          ],
        ),
        if (result == null)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Isi modal awal atau setoran bulanan, imbal hasil, dan lama (1-60 tahun).',
              textAlign: TextAlign.center,
            ),
          )
        else ...[
          _resultCard(context, [
            _row('Nilai akhir', _rp(result.finalValue), bold: true),
            _row('Total modal yang disetor', _rp(result.totalInvested)),
            _row('Keuntungan', _rp(result.gain),
                color: result.gain >= 0
                    ? context.ledga.income
                    : context.ledga.expense),
            if (result.tax > 0) ...[
              _row('Pajak atas keuntungan', '-${_rp(result.tax)}'),
              _row('Nilai akhir setelah pajak', _rp(result.netValue), bold: true),
            ],
            if ((_num(_inflation) ?? 0) > 0)
              _row('Nilai riil (daya beli hari ini)', _rp(result.realValue)),
          ]),
          const SizedBox(height: 16),
          SizedBox(height: 200, child: _GrowthChart(result: result, initial: initial)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.circle,
                  size: 10, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 4),
              const Text('Nilai investasi', style: TextStyle(fontSize: 12)),
              const SizedBox(width: 16),
              Icon(Icons.circle,
                  size: 10, color: Theme.of(context).colorScheme.outline),
              const SizedBox(width: 4),
              const Text('Total setoran', style: TextStyle(fontSize: 12)),
            ],
          ),
          _note(
            context,
            'Proyeksi dengan imbal hasil tetap; hasil nyata bisa berbeda dan '
            'investasi bisa rugi. Setoran dianggap masuk di akhir tiap bulan.',
          ),
        ],
      ],
    );
  }
}

class _GrowthChart extends StatelessWidget {
  final ProjectionResult result;
  final double initial;
  const _GrowthChart({required this.result, required this.initial});

  @override
  Widget build(BuildContext context) {
    final valueSpots = [
      FlSpot(0, initial),
      for (final y in result.years) FlSpot(y.year.toDouble(), y.value),
    ];
    final investedSpots = [
      FlSpot(0, initial),
      for (final y in result.years) FlSpot(y.year.toDouble(), y.invested),
    ];
    final lastYear = result.years.length;
    final interval = lastYear <= 10 ? 1.0 : (lastYear / 10).ceilToDouble();

    return LineChart(LineChartData(
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        leftTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        topTitles: const AxisTitles(),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: interval,
            reservedSize: 24,
            getTitlesWidget: (value, meta) => Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('${value.toInt()}th', style: const TextStyle(fontSize: 10)),
            ),
          ),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: investedSpots,
          color: Theme.of(context).colorScheme.outline,
          barWidth: 2,
          dotData: const FlDotData(show: false),
        ),
        LineChartBarData(
          spots: valueSpots,
          color: Theme.of(context).colorScheme.primary,
          barWidth: 3,
          dotData: const FlDotData(show: false),
        ),
      ],
    ));
  }
}

// ------------------------------------------------------------------- Bunga

class _SavingsTab extends StatefulWidget {
  const _SavingsTab();

  @override
  State<_SavingsTab> createState() => _SavingsTabState();
}

class _SavingsTabState extends State<_SavingsTab> {
  final _initial = TextEditingController();
  final _monthly = TextEditingController();
  final _rate = TextEditingController();
  final _months = TextEditingController(text: '12');
  final _tax = TextEditingController();
  final _taxFree = TextEditingController();
  String _frequency = 'monthly';
  bool _compound = true;

  @override
  void dispose() {
    for (final c in [_initial, _monthly, _rate, _months, _tax, _taxFree]) {
      c.dispose();
    }
    super.dispose();
  }

  void _refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final months = _num(_months)?.round();
    final rate = _num(_rate);
    final initial = _num(_initial) ?? 0;
    final monthly = _num(_monthly) ?? 0;
    SavingsResult? result;
    if (months != null &&
        months > 0 &&
        months <= 600 &&
        rate != null &&
        rate >= 0 &&
        (initial > 0 || monthly > 0)) {
      result = simulateSavings(
        initial: initial,
        monthly: monthly,
        ratePercent: rate,
        frequency: _frequency,
        months: months,
        start: DateTime.now(),
        taxPercent: _num(_tax) ?? 0,
        taxFreeUpTo: _num(_taxFree),
        compound: _compound,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _field(_initial, 'Saldo / deposito awal', prefix: 'Rp ', onChanged: _refresh),
        _field(_monthly, 'Setoran per bulan (opsional)',
            prefix: 'Rp ', onChanged: _refresh),
        Row(
          children: [
            Expanded(
              child: _field(_rate, 'Bunga per tahun', suffix: '%', onChanged: _refresh),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _field(_months, 'Lama', suffix: 'bulan', onChanged: _refresh),
            ),
          ],
        ),
        Text('Bunga cair', style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: [
            for (final e in interestFrequencyLabels.entries)
              ButtonSegment(value: e.key, label: Text(e.value)),
          ],
          selected: {_frequency},
          onSelectionChanged: (s) => setState(() => _frequency = s.first),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Bunga masuk saldo (berbunga lagi)'),
          subtitle: const Text('Matikan jika bunga ditarik, mis. deposito tanpa ARO'),
          value: _compound,
          onChanged: (v) => setState(() => _compound = v),
        ),
        Row(
          children: [
            Expanded(
              child: _field(_tax, 'Pajak bunga (opsional)',
                  suffix: '%', onChanged: _refresh),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _field(_taxFree, 'Bebas pajak jika saldo ≤',
                  prefix: 'Rp ', onChanged: _refresh),
            ),
          ],
        ),
        if (result == null)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Isi saldo awal atau setoran bulanan, bunga per tahun, dan lama.',
              textAlign: TextAlign.center,
            ),
          )
        else ...[
          _resultCard(context, [
            _row('Saldo akhir', _rp(result.finalBalance), bold: true),
            _row('Total setoran', _rp(result.totalDeposits)),
            _row('Bunga kotor', _rp(result.grossInterest)),
            if (result.tax > 0) _row('Pajak bunga', '-${_rp(result.tax)}'),
            _row('Bunga bersih diterima', _rp(result.netInterestPaid),
                bold: true, color: context.ledga.income),
            if (result.pendingInterest > 0.5)
              _row('Bunga berjalan (belum cair)', _rp(result.pendingInterest)),
          ]),
          _note(
            context,
            'Dihitung harian dari saldo awal hari dengan pembagi 365, sama '
            'seperti bunga otomatis di aplikasi, mulai hari ini. Bank bisa '
            'memakai aturan sendiri, jadi anggap ini perkiraan.',
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------- Pajak

class _TaxType {
  final String label;
  final double rate;
  final String amountLabel;
  final String note;
  const _TaxType(this.label, this.rate, this.amountLabel, this.note);
}

const _taxTypes = <String, _TaxType>{
  'interest': _TaxType(
    'Bunga tabungan / deposito',
    20,
    'Bunga kotor',
    'PPh final 20% dari bunga bruto, dipotong bank. Tidak dipotong jika '
        'saldo Rp7,5 juta ke bawah.',
  ),
  'stock': _TaxType(
    'Jual saham di bursa',
    0.1,
    'Nilai penjualan (bruto)',
    'PPh final 0,1% dari nilai penjualan, bukan dari untung. Tetap dipotong '
        'walau jual rugi. Saham pendiri punya tambahan tarif.',
  ),
  'dividend': _TaxType(
    'Dividen (orang pribadi)',
    10,
    'Dividen bruto',
    'PPh final paling tinggi 10%. Dividen dalam negeri bisa dikecualikan '
        'jika diinvestasikan di Indonesia sesuai syarat; cek ketentuan terbaru.',
  ),
  'bond': _TaxType(
    'Bunga obligasi (kupon)',
    10,
    'Kupon bruto',
    'PPh final 10% dari bunga bruto sesuai masa kepemilikan obligasi.',
  ),
  'custom': _TaxType(
    'Lainnya (tarif sendiri)',
    0,
    'Penghasilan bruto',
    'Isi tarif sesuai jenis penghasilanmu.',
  ),
};

class _TaxTab extends StatefulWidget {
  const _TaxTab();

  @override
  State<_TaxTab> createState() => _TaxTabState();
}

class _TaxTabState extends State<_TaxTab> {
  String _type = 'interest';
  final _amount = TextEditingController();
  final _rate = TextEditingController(text: '20');
  final _balance = TextEditingController();
  final _threshold = TextEditingController(text: '7500000');

  @override
  void dispose() {
    for (final c in [_amount, _rate, _balance, _threshold]) {
      c.dispose();
    }
    super.dispose();
  }

  void _refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final type = _taxTypes[_type]!;
    final amount = _num(_amount);
    final rate = _num(_rate);

    double? tax;
    if (amount != null && amount > 0 && rate != null && rate >= 0) {
      tax = _type == 'interest'
          ? interestTax(
              grossInterest: amount,
              ratePercent: rate,
              balance: _num(_balance),
              taxFreeUpTo: _num(_threshold) ?? 7500000,
            )
          : flatTax(amount, rate);
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        LedgaSelect<String>(
          value: _type,
          decoration: const InputDecoration(
              labelText: 'Jenis penghasilan', border: OutlineInputBorder()),
          items: [
            for (final e in _taxTypes.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value.label)),
          ],
          onChanged: (v) {
            if (v == null) return;
            setState(() {
              _type = v;
              final preset = _taxTypes[v]!.rate;
              _rate.text = preset == 0
                  ? ''
                  : (preset == preset.roundToDouble()
                      ? preset.toStringAsFixed(0)
                      : preset.toString());
            });
          },
        ),
        const SizedBox(height: 12),
        _field(_amount, type.amountLabel, prefix: 'Rp ', onChanged: _refresh),
        _field(_rate, 'Tarif', suffix: '%', helper: 'Bisa diubah', onChanged: _refresh),
        if (_type == 'interest') ...[
          _field(_balance, 'Saldo tabungan (opsional)',
              prefix: 'Rp ',
              helper: 'Jika diisi dan ≤ batas, bunga tidak dipotong pajak',
              onChanged: _refresh),
          _field(_threshold, 'Batas bebas pajak', prefix: 'Rp ', onChanged: _refresh),
        ],
        if (tax == null)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Isi jumlah dan tarif untuk melihat pajaknya.',
                textAlign: TextAlign.center),
          )
        else
          _resultCard(context, [
            _row('Jumlah bruto', _rp(amount!)),
            _row('Pajak', '-${_rp(tax)}',
                bold: true, color: context.ledga.expense),
            _row('Diterima bersih', _rp(amount - tax), bold: true),
          ]),
        _note(
          context,
          '${type.note}\n\nTarif di atas berlaku untuk wajib pajak orang pribadi '
          'dalam negeri dan bisa berubah; ini perkiraan, bukan nasihat pajak. '
          'Rujuk bukti potong bank/broker atau DJP untuk angka resmi.',
        ),
      ],
    );
  }
}
