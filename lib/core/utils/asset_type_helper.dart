import 'package:flutter/material.dart';

/// Pemetaan jenis aset investasi (disimpan sebagai string di database)
/// ke label, ikon, dan satuan kuantitas default.
class AssetTypeHelper {
  AssetTypeHelper._();

  static const Map<String, String> labels = {
    'stock': 'Saham',
    'gold': 'Emas',
    'bond': 'Obligasi',
    'mutualFund': 'Reksadana',
  };

  static const Map<String, IconData> icons = {
    'stock': Icons.show_chart,
    'gold': Icons.workspace_premium_outlined,
    'bond': Icons.description_outlined,
    'mutualFund': Icons.pie_chart_outline,
  };

  /// Satuan kuantitas default untuk tiap jenis aset.
  static const Map<String, String> defaultUnits = {
    'stock': 'lembar',
    'gold': 'gram',
    'bond': 'lembar',
    'mutualFund': 'unit',
  };

  static String labelFor(String type) => labels[type] ?? type;

  static IconData iconFor(String type) => icons[type] ?? Icons.inventory_2_outlined;

  static String defaultUnitFor(String type) => defaultUnits[type] ?? 'unit';
}
