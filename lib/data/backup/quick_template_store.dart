import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Penyimpanan template transaksi cepat, dipakai Beranda dan backup.
class QuickTemplateStore {
  static const _key = 'quick_templates';

  /// Naik setiap kali isi berubah, supaya Beranda memuat ulang.
  static final ValueNotifier<int> changes = ValueNotifier(0);

  static Future<List<Map<String, dynamic>>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_key) ?? [])
        .map((e) => jsonDecode(e) as Map<String, dynamic>)
        .toList();
  }

  static Future<void> save(List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, items.map(jsonEncode).toList());
    changes.value++;
  }
}
