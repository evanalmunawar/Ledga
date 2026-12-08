import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _modePrefKey = 'exchange_rate_mode'; // 'manual' | 'automatic'
const _manualRateKey = 'exchange_rate_manual_usd_idr';
const _cachedRateKey = 'exchange_rate_cached_usd_idr';
const _cachedAtKey = 'exchange_rate_cached_at';

/// Mode penentuan kurs USD->IDR yang dipilih pengguna.
enum ExchangeRateMode { manual, automatic }

/// Status hasil pengecekan/refresh kurs, dipakai UI untuk menampilkan
/// pesan yang sesuai (berhasil, gagal karena offline, dll).
enum ExchangeRateRefreshStatus { success, failedNoInternet, failedOther, skippedNotStale }

class ExchangeRateRefreshResult {
  final ExchangeRateRefreshStatus status;
  final double? rate;

  const ExchangeRateRefreshResult(this.status, this.rate);
}

/// Mengelola pengaturan kurs mata uang USD -> IDR: mode manual (pengguna
/// isi sendiri, tidak pernah berubah sampai diubah manual lagi) atau mode
/// otomatis (ambil dari API saat online, dicache untuk dipakai saat
/// offline).
///
/// Sengaja hanya menangani pasangan USD->IDR (bukan tabel kurs umum)
/// karena itu satu-satunya pasangan mata uang yang didukung aplikasi ini
/// saat ini (lihat [AppConstants.supportedCurrencies]).
class ExchangeRateRepository {
  /// Kurs dianggap "basi" (perlu di-refresh) jika sudah lebih lama dari ini
  /// sejak terakhir berhasil diambil dari API.
  static const Duration staleAfter = Duration(hours: 6);

  /// Endpoint gratis tanpa API key dari ExchangeRate-API (open.er-api.com).
  /// Update rate sekali per hari di sisi penyedia -- lebih dari cukup untuk
  /// kebutuhan kita yang refresh paling sering tiap 6 jam.
  static const String _apiUrl = 'https://open.er-api.com/v6/latest/USD';

  Future<ExchangeRateMode> getMode() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_modePrefKey);
    return value == 'manual' ? ExchangeRateMode.manual : ExchangeRateMode.automatic;
  }

  Future<void> setMode(ExchangeRateMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_modePrefKey, mode == ExchangeRateMode.manual ? 'manual' : 'automatic');
  }

  /// Menyimpan kurs manual yang diisi pengguna. Tidak memengaruhi cache
  /// kurs otomatis sama sekali -- keduanya disimpan terpisah, sehingga
  /// berpindah mode manual -> otomatis -> manual lagi tidak saling menimpa.
  Future<void> setManualRate(double rate) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_manualRateKey, rate);
  }

  Future<double?> getManualRate() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_manualRateKey);
  }

  Future<double?> _getCachedRate() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_cachedRateKey);
  }

  Future<DateTime?> getCachedAt() async {
    final prefs = await SharedPreferences.getInstance();
    final iso = prefs.getString(_cachedAtKey);
    return iso != null ? DateTime.tryParse(iso) : null;
  }

  Future<bool> _isCacheStale() async {
    final cachedAt = await getCachedAt();
    if (cachedAt == null) return true;
    return DateTime.now().difference(cachedAt) > staleAfter;
  }

  /// Kurs USD->IDR yang SEDANG BERLAKU untuk dipakai di seluruh aplikasi,
  /// sesuai mode yang aktif:
  /// - Manual: selalu kurs yang diisi pengguna, tidak pernah berubah
  ///   sendiri walau ada koneksi internet.
  /// - Otomatis: kurs cache hasil fetch API terakhir yang berhasil. Nilai
  ///   ini TIDAK melakukan fetch baru -- hanya membaca apa yang sudah ada
  ///   di cache. Pemanggil yang ingin memicu refresh harus memanggil
  ///   [refreshIfStale] atau [forceRefresh] secara eksplisit (biasanya
  ///   sekali saat aplikasi dibuka).
  ///
  /// Mengembalikan null jika belum ada nilai sama sekali (mis. mode
  /// otomatis tapi belum pernah berhasil fetch, atau mode manual tapi
  /// belum pernah diisi).
  Future<double?> getActiveRate() async {
    final mode = await getMode();
    if (mode == ExchangeRateMode.manual) {
      return getManualRate();
    }
    return _getCachedRate();
  }

  /// Mengambil kurs terbaru dari API dan menyimpannya ke cache, TANPA
  /// peduli apakah cache saat ini masih segar atau sudah basi. Dipakai
  /// untuk tombol "Refresh sekarang" manual di halaman pengaturan.
  ///
  /// Hanya efektif jika mode saat ini adalah otomatis -- di mode manual,
  /// method ini tidak melakukan apa pun (mengembalikan skippedNotStale)
  /// karena kurs manual sengaja tidak boleh tertimpa data API.
  Future<ExchangeRateRefreshResult> forceRefresh() async {
    final mode = await getMode();
    if (mode == ExchangeRateMode.manual) {
      return const ExchangeRateRefreshResult(
        ExchangeRateRefreshStatus.skippedNotStale,
        null,
      );
    }
    return _fetchAndCache();
  }

  /// Memicu refresh dari API HANYA JIKA mode saat ini otomatis DAN cache
  /// sudah basi (lebih lama dari [staleAfter]). Dipanggil otomatis setiap
  /// kali aplikasi dibuka -- aman dipanggil berkali-kali karena tidak
  /// melakukan apa-apa jika cache masih segar atau mode sedang manual.
  Future<ExchangeRateRefreshResult> refreshIfStale() async {
    final mode = await getMode();
    if (mode == ExchangeRateMode.manual) {
      return const ExchangeRateRefreshResult(
        ExchangeRateRefreshStatus.skippedNotStale,
        null,
      );
    }

    final isStale = await _isCacheStale();
    if (!isStale) {
      return ExchangeRateRefreshResult(
        ExchangeRateRefreshStatus.skippedNotStale,
        await _getCachedRate(),
      );
    }

    return _fetchAndCache();
  }

  Future<ExchangeRateRefreshResult> _fetchAndCache() async {
    try {
      final response = await http.get(Uri.parse(_apiUrl)).timeout(
            const Duration(seconds: 10),
          );

      if (response.statusCode != 200) {
        return const ExchangeRateRefreshResult(
          ExchangeRateRefreshStatus.failedOther,
          null,
        );
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      if (json['result'] != 'success') {
        return const ExchangeRateRefreshResult(
          ExchangeRateRefreshStatus.failedOther,
          null,
        );
      }

      final rates = json['rates'] as Map<String, dynamic>;
      final idrRate = (rates['IDR'] as num).toDouble();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_cachedRateKey, idrRate);
      await prefs.setString(_cachedAtKey, DateTime.now().toIso8601String());

      return ExchangeRateRefreshResult(ExchangeRateRefreshStatus.success, idrRate);
    } on Exception {
      // Mencakup kegagalan DNS/koneksi (offline), timeout, dan error parsing
      // JSON -- semuanya diperlakukan sama: gagal refresh, tetap pakai
      // cache lama yang sudah ada (jika ada).
      return const ExchangeRateRefreshResult(
        ExchangeRateRefreshStatus.failedNoInternet,
        null,
      );
    }
  }
}
