import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../providers/period_filter_provider.dart';

/// Bar filter periode: pilihan Hari/Minggu/Bulan/Tahun/Semua, plus navigasi
/// maju-mundur dan label rentang tanggal yang sedang aktif.
///
/// Format tanggal mengikuti locale perangkat pengguna (lewat
/// `Localizations.localeOf(context)`), bukan locale yang di-hardcode.
class PeriodFilterBar extends ConsumerWidget {
  const PeriodFilterBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(periodFilterProvider);
    final notifier = ref.read(periodFilterProvider.notifier);
    final localeName = Localizations.localeOf(context).toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: PeriodType.values.map((type) {
              final isSelected = filter.type == type;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(_labelForType(type)),
                  selected: isSelected,
                  onSelected: (_) => notifier.setType(type),
                ),
              );
            }).toList(),
          ),
        ),
        if (filter.type != PeriodType.all) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: notifier.goToPrevious,
                tooltip: 'Sebelumnya',
              ),
              Expanded(
                child: InkWell(
                  onTap: notifier.goToToday,
                  child: Center(
                    child: Text(
                      _formatRangeLabel(filter, localeName),
                      style: Theme.of(context).textTheme.titleSmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: notifier.goToNext,
                tooltip: 'Berikutnya',
              ),
            ],
          ),
        ],
      ],
    );
  }

  String _labelForType(PeriodType type) {
    switch (type) {
      case PeriodType.day:
        return 'Hari';
      case PeriodType.week:
        return 'Minggu';
      case PeriodType.month:
        return 'Bulan';
      case PeriodType.year:
        return 'Tahun';
      case PeriodType.all:
        return 'Semua';
    }
  }

  String _formatRangeLabel(PeriodFilter filter, String localeName) {
    switch (filter.type) {
      case PeriodType.day:
        return DateFormat.yMMMMd(localeName).format(filter.anchor);
      case PeriodType.week:
        final start = filter.start;
        final end = filter.start.add(const Duration(days: 6));
        final startStr = DateFormat.MMMd(localeName).format(start);
        final endStr = DateFormat.MMMd(localeName).format(end);
        return '$startStr - $endStr';
      case PeriodType.month:
        return DateFormat.yMMMM(localeName).format(filter.anchor);
      case PeriodType.year:
        return DateFormat.y(localeName).format(filter.anchor);
      case PeriodType.all:
        return 'Semua waktu';
    }
  }
}
