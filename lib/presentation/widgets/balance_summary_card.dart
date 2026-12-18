import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../providers/hide_balance_provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/ledga_icons.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/l10n/l10n.dart';

/// Kartu besar di beranda berbentuk tiket struk: saldo dan grafik batang
/// pengeluaran 7 hari di atas, garis sobekan, lalu pemasukan dan pengeluaran
/// bulan berjalan di bagian bawah.
class BalanceSummaryCard extends ConsumerWidget {
  final double totalBalance;
  final double totalIncome;
  final double totalExpense;

  /// Pengeluaran 7 hari terakhir (indeks terakhir = hari ini). Boleh kosong.
  final List<double> weekExpense;

  const BalanceSummaryCard({
    super.key,
    required this.totalBalance,
    required this.totalIncome,
    required this.totalExpense,
    this.weekExpense = const [],
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(hideBalanceProvider);
    final l = context.ledga;
    final page = Theme.of(context).scaffoldBackgroundColor;
    final locale = Localizations.localeOf(context).toString();
    final month = DateFormat('MMM yyyy', locale).format(DateTime.now());

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
          decoration: BoxDecoration(
            color: l.hero,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(32),
              topRight: Radius.circular(32),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    tr('Total saldo', 'Total balance'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  Transform.rotate(
                    angle: 0.07,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.sun,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        month,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  hidden ? 'Rp ••••••' : CurrencyFormatter.format(totalBalance),
                  style: const TextStyle(
                    fontFamily: 'BricolageGrotesque',
                    fontWeight: FontWeight.w800,
                    fontSize: 40,
                    letterSpacing: -1.5,
                    color: Colors.white,
                  ),
                ),
              ),
              if (weekExpense.length == 7 && !hidden) ...[
                const SizedBox(height: 10),
                _WeekBars(values: weekExpense),
              ],
            ],
          ),
        ),
        SizedBox(
          height: 20,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: ColoredBox(color: l.hero)),
              Positioned(
                left: 18,
                right: 18,
                top: 9,
                child: CustomPaint(
                  size: const Size(double.infinity, 2),
                  painter: _DashPainter(Colors.white.withOpacity(0.45)),
                ),
              ),
              Positioned(left: -10, top: 0, child: _Notch(page)),
              Positioned(right: -10, top: 0, child: _Notch(page)),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
          decoration: BoxDecoration(
            color: l.stub,
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(12),
              bottomRight: Radius.circular(32),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _SummaryItem(
                  label: tr('Pemasukan', 'Income'),
                  amount: totalIncome,
                  markup: LedgaIcons.down,
                  chip: const Color(0xFFBFF5EC),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SummaryItem(
                  label: tr('Pengeluaran', 'Expenses'),
                  amount: totalExpense,
                  markup: LedgaIcons.up,
                  chip: const Color(0xFFFFC9BD),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Notch extends StatelessWidget {
  final Color color;

  const _Notch(this.color);

  @override
  Widget build(BuildContext context) => Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

class _DashPainter extends CustomPainter {
  final Color color;

  const _DashPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (double x = 0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, 1), Offset(x + 5, 1), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// Batang kecil pengeluaran 7 hari; batang hari ini berwarna kuning.
class _WeekBars extends StatelessWidget {
  final List<double> values;

  const _WeekBars({required this.values});

  @override
  Widget build(BuildContext context) {
    final maxV = values.fold<double>(0, (m, v) => v > m ? v : m);
    return SizedBox(
      height: 36,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: maxV <= 0 ? 6 : 6 + 30 * (values[i] / maxV),
                decoration: BoxDecoration(
                  color: i == values.length - 1
                      ? AppColors.sun
                      : Colors.white.withOpacity(0.32),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryItem extends ConsumerWidget {
  final String label;
  final double amount;
  final String markup;
  final Color chip;

  const _SummaryItem({
    required this.label,
    required this.amount,
    required this.markup,
    required this.chip,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: chip,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: LedgaIcon(markup, size: 16, color: AppColors.ink),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                ref.watch(hideBalanceProvider)
                    ? 'Rp ••••••'
                    : CurrencyFormatter.format(amount),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
