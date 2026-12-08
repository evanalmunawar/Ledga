import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/exchange_rate_repository.dart';

final exchangeRateRepositoryProvider = Provider<ExchangeRateRepository>((ref) {
  return ExchangeRateRepository();
});

/// State kurs USD->IDR yang sedang aktif, dipakai di seluruh aplikasi untuk
/// konversi nilai saham US, dsb. Dimuat sekali saat provider pertama
/// dibaca, dan diperbarui lewat [ExchangeRateNotifier] saat pengguna
/// mengubah mode/nilai manual atau saat refresh otomatis berhasil.
class ExchangeRateState {
  final ExchangeRateMode mode;
  final double? rate;
  final DateTime? lastUpdated;

  const ExchangeRateState({required this.mode, this.rate, this.lastUpdated});

  ExchangeRateState copyWith({
    ExchangeRateMode? mode,
    double? rate,
    DateTime? lastUpdated,
  }) {
    return ExchangeRateState(
      mode: mode ?? this.mode,
      rate: rate ?? this.rate,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }
}

class ExchangeRateNotifier extends StateNotifier<ExchangeRateState> {
  final ExchangeRateRepository _repo;

  ExchangeRateNotifier(this._repo)
      : super(const ExchangeRateState(mode: ExchangeRateMode.automatic)) {
    _load();
  }

  Future<void> _load() async {
    final mode = await _repo.getMode();
    final rate = await _repo.getActiveRate();
    final lastUpdated = mode == ExchangeRateMode.automatic ? await _repo.getCachedAt() : null;
    state = ExchangeRateState(mode: mode, rate: rate, lastUpdated: lastUpdated);
  }

  /// Memicu refresh dari API jika mode otomatis dan cache sudah basi.
  /// Aman dipanggil setiap kali aplikasi dibuka -- tidak melakukan apa pun
  /// jika mode manual atau cache masih segar.
  Future<void> refreshIfStale() async {
    final result = await _repo.refreshIfStale();
    if (result.status == ExchangeRateRefreshStatus.success) {
      final lastUpdated = await _repo.getCachedAt();
      state = state.copyWith(rate: result.rate, lastUpdated: lastUpdated);
    }
  }

  /// Memaksa refresh dari API sekarang juga (dipakai tombol "Refresh" di
  /// pengaturan). Mengembalikan status untuk ditampilkan sebagai pesan ke
  /// pengguna (berhasil/gagal karena offline/dll).
  Future<ExchangeRateRefreshResult> forceRefresh() async {
    final result = await _repo.forceRefresh();
    if (result.status == ExchangeRateRefreshStatus.success) {
      final lastUpdated = await _repo.getCachedAt();
      state = state.copyWith(rate: result.rate, lastUpdated: lastUpdated);
    }
    return result;
  }

  Future<void> setMode(ExchangeRateMode mode) async {
    await _repo.setMode(mode);
    await _load();
  }

  /// Menyimpan kurs manual baru. Tidak berpengaruh ke cache kurs otomatis
  /// sama sekali -- keduanya independen.
  Future<void> setManualRate(double rate) async {
    await _repo.setManualRate(rate);
    await _load();
  }
}

final exchangeRateProvider =
    StateNotifierProvider<ExchangeRateNotifier, ExchangeRateState>((ref) {
  return ExchangeRateNotifier(ref.watch(exchangeRateRepositoryProvider));
});
