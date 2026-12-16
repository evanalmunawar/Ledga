import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/net_worth_math.dart';
import '../../providers/data_providers.dart';
import '../../providers/net_worth_providers.dart';

class NetWorthScreen extends ConsumerWidget {
  const NetWorthScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nw = ref.watch(netWorthProvider);
    final points = netWorthChartPoints(
        ref.watch(netWorthSnapshotsProvider).value ?? const []);
    final change = netWorthChange(points);
    final needsRate = ref.watch(totalBalanceNeedsExchangeRateProvider);

    Widget row(String label, double value, {Color? color, bool bold = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label),
            Text(
              CurrencyFormatter.format(value),
              style: TextStyle(
                color: color,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Kekayaan Bersih')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Kekayaan bersih',
                    style: TextStyle(color: AppColors.primary, fontSize: 12)),
                Text(
                  CurrencyFormatter.format(nw.net),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (change != null)
                  Text(
                    '${change >= 0 ? '+' : '-'}${CurrencyFormatter.format(change.abs())} '
                    'sejak ${DateFormat('d MMM yyyy', 'id_ID').format(points.first.day)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: change >= 0 ? AppColors.income : AppColors.expense,
                    ),
                  ),
              ],
            ),
          ),
          if (needsRate) ...[
            const SizedBox(height: 12),
            Card(
              color: AppColors.expense.withOpacity(0.1),
              child: const ListTile(
                leading: Icon(Icons.warning_amber_rounded, color: AppColors.expense),
                title: Text('Kurs USD belum diatur'),
                subtitle: Text('Saldo atau aset USD belum ikut terhitung dengan benar.'),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text('Aset', style: Theme.of(context).textTheme.titleSmall),
          row('Dompet & kas', nw.wallets),
          row('Investasi', nw.investments),
          row('Piutang (belum dikembalikan)', nw.receivables),
          const Divider(),
          row('Total aset', nw.assets, bold: true, color: AppColors.income),
          const SizedBox(height: 16),
          Text('Kewajiban', style: Theme.of(context).textTheme.titleSmall),
          row('Utang (sisa)', nw.debts),
          const Divider(),
          row('Total kewajiban', nw.debts, bold: true, color: AppColors.expense),
          const SizedBox(height: 24),
          Text('Tren', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 12),
          if (points.length < 2)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Grafik muncul setelah ada data dari dua hari berbeda. Aplikasi '
                'mencatat kekayaan bersihmu otomatis tiap kali dipakai.',
                textAlign: TextAlign.center,
              ),
            )
          else
            SizedBox(height: 200, child: _TrendChart(points: points)),
          const SizedBox(height: 16),
          Text(
            'Nilai investasi memakai harga pasar terakhir yang kamu catat '
            '(atau modal jika belum ada valuasi), ditambah saldo kas di akun '
            'investasi. Target tabungan tidak dihitung terpisah karena '
            'uangnya sudah ada di dompet. Riwayat tren dimulai sejak fitur ini dipakai.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _TrendChart extends StatelessWidget {
  final List<NetWorthPoint> points;
  const _TrendChart({required this.points});

  @override
  Widget build(BuildContext context) {
    final monthly = points.length <= 12 &&
        points.map((p) => '${p.day.year}-${p.day.month}').toSet().length == points.length;
    final spots = [
      for (var i = 0; i < points.length; i++) FlSpot(i.toDouble(), points[i].netWorth),
    ];
    final labelEvery = (points.length / 5).ceil().clamp(1, 1000);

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
            reservedSize: 26,
            interval: labelEvery.toDouble(),
            getTitlesWidget: (value, meta) {
              final i = value.toInt();
              if (i < 0 || i >= points.length) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  DateFormat(monthly ? 'MMM' : 'd/M', 'id_ID').format(points[i].day),
                  style: const TextStyle(fontSize: 10),
                ),
              );
            },
          ),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          color: AppColors.primary,
          barWidth: 3,
          isCurved: false,
          dotData: FlDotData(show: points.length <= 12),
          belowBarData: BarAreaData(
            show: true,
            color: AppColors.primary.withOpacity(0.08),
          ),
        ),
      ],
    ));
  }
}
