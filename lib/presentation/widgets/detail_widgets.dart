import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/ledga_icons.dart';

/// Kartu utama di layar detail: label kecil, angka besar berfont Bricolage,
/// bar progres opsional, dan keterangan. Bentuknya mengikuti kartu saldo
/// (sudut bawah kiri lebih kecil).
class DetailHeroCard extends StatelessWidget {
  final String label;
  final String value;
  final String? caption;
  final double? progress;
  final Color color;
  final Widget? leading;

  const DetailHeroCard({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    this.caption,
    this.progress,
    this.leading,
  });

  /// Warna kartu menurut jenis transaksi: pemasukan teal, pengeluaran koral
  /// pekat, transfer ungu pekat. Teks putih tetap terbaca di semua tema.
  static Color colorForType(BuildContext context, String type) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    switch (type) {
      case 'expense':
        return dark ? const Color(0xFF7A2E22) : const Color(0xFFB83A22);
      case 'income':
        return context.ledga.hero;
      default:
        return dark ? const Color(0xFF3D3578) : const Color(0xFF4B3BE0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(32),
          topRight: Radius.circular(32),
          bottomRight: Radius.circular(32),
          bottomLeft: Radius.circular(12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading != null) ...[leading!, const SizedBox(height: 14)],
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontFamily: 'BricolageGrotesque',
                fontWeight: FontWeight.w800,
                fontSize: 36,
                letterSpacing: -1.2,
                color: Colors.white,
              ),
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress!.clamp(0.0, 1.0).toDouble(),
                minHeight: 10,
                color: AppColors.sun,
                backgroundColor: Colors.white.withOpacity(0.25),
              ),
            ),
          ],
          if (caption != null && caption!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              caption!,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

/// Panel membulat berisi baris-baris, dipisah garis tipis.
class InfoPanel extends StatelessWidget {
  final List<Widget> children;

  const InfoPanel({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(Divider(
            height: 1, indent: 18, endIndent: 18, color: s.outlineVariant));
      }
      rows.add(children[i]);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Material(
        color: s.surfaceContainer,
        child: Column(children: rows),
      ),
    );
  }
}

/// Satu baris label dan nilai di dalam [InfoPanel]. Bila [copyable], mengetuk
/// baris menyalin nilainya.
class InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool copyable;

  const InfoRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.copyable = false,
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    void copy() {
      Clipboard.setData(ClipboardData(text: value));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$label disalin')),
      );
    }

    return InkWell(
      onTap: copyable ? copy : null,
      onLongPress: copyable ? null : copy,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 4,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: s.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 6,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: valueColor,
                      ),
                    ),
                  ),
                  if (copyable) ...[
                    const SizedBox(width: 8),
                    LedgaIcon(LedgaIcons.copy,
                        size: 16, color: s.onSurfaceVariant),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Judul bagian di layar detail (mis. "Riwayat pembayaran").
class DetailSectionTitle extends StatelessWidget {
  final String text;

  const DetailSectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
