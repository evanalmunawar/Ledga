import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Limit dan tanggal jatuh tempo kartu kredit/paylater, per id akun:
/// {id: {'limit': num, 'due': int}}.
class CardInfoStore {
  static const _key = 'card_info';

  static Future<Map<String, dynamic>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
  }

  static Future<void> save(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(data));
  }
}
