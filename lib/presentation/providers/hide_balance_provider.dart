import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final hideBalanceProvider =
    StateNotifierProvider<HideBalance, bool>((ref) => HideBalance());

class HideBalance extends StateNotifier<bool> {
  HideBalance() : super(false) {
    SharedPreferences.getInstance()
        .then((p) => state = p.getBool('hide_balance') ?? false);
  }

  Future<void> toggle() async {
    state = !state;
    final p = await SharedPreferences.getInstance();
    await p.setBool('hide_balance', state);
  }
}
