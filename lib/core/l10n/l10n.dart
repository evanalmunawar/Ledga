import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bahasa aplikasi: 'auto' (ikut perangkat), 'id', atau 'en'.
class L10n {
  static const _key = 'language';
  static String choice = 'auto';

  static String get code {
    if (choice != 'auto') return choice;
    return PlatformDispatcher.instance.locale.languageCode == 'id'
        ? 'id'
        : 'en';
  }

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    choice = prefs.getString(_key) ?? 'auto';
  }

  static Future<void> set(String value) async {
    choice = value;
    // Bangun ulang semua widget (termasuk yang const) tanpa reset navigasi.
    void visit(Element e) {
      e.markNeedsBuild();
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, value);
  }
}

/// Teks dua bahasa: tr('Simpan', 'Save').
String tr(String id, String en) => L10n.code == 'id' ? id : en;
