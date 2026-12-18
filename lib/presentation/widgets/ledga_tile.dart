import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/ledga_icons.dart';

/// Pasangan warna ikon (depan) dan latar lembut (belakang) sebuah ubin.
class TileColors {
  final Color fg;
  final Color bg;

  const TileColors(this.fg, this.bg);

  /// Warna ubin untuk jenis transaksi: pengeluaran koral, pemasukan teal,
  /// transfer lilac.
  factory TileColors.forTransaction(BuildContext context, String type) {
    final l = context.ledga;
    switch (type) {
      case 'expense':
        return TileColors(l.expense, l.expenseSoft);
      case 'income':
        return TileColors(l.income, l.incomeSoft);
      default:
        return TileColors(l.lilac, l.lilacSoft);
    }
  }

  factory TileColors.sun(BuildContext context) {
    final l = context.ledga;
    return TileColors(l.onSunSoft, l.sunSoft);
  }

  factory TileColors.lilac(BuildContext context) {
    final l = context.ledga;
    return TileColors(l.lilac, l.lilacSoft);
  }

  factory TileColors.primary(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return TileColors(s.onPrimaryContainer, s.primaryContainer);
  }
}

/// Ubin ikon berbentuk squircle dengan latar lembut, dipakai untuk kategori,
/// dompet, dan template.
class LedgaTile extends StatelessWidget {
  final String markup;
  final TileColors colors;
  final double size;
  final double radius;
  final double? iconSize;

  const LedgaTile({
    super.key,
    required this.markup,
    required this.colors,
    this.size = 46,
    this.radius = 16,
    this.iconSize,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: LedgaIcon(
        markup,
        size: iconSize ?? size * 0.48,
        color: colors.fg,
      ),
    );
  }
}

/// Keadaan kosong yang ramah: ubin ikon besar dan teks.
class LedgaEmptyState extends StatelessWidget {
  final String markup;
  final String message;

  const LedgaEmptyState({super.key, required this.markup, required this.message});

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.rotate(
              angle: -0.08,
              child: LedgaTile(
                markup: markup,
                colors: TileColors.sun(context),
                size: 72,
                radius: 24,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: s.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
