import '../constants/app_constants.dart';

/// Mengonversi sebuah nilai dari [currencyCode] ke IDR, memakai [usdToIdrRate]
/// jika currencynya USD. Mata uang lain (termasuk IDR sendiri) dikembalikan
/// apa adanya karena aplikasi ini hanya mendukung IDR dan USD
/// (lihat [AppConstants.supportedCurrencies]).
///
/// Dipakai setiap kali nilai dari akun/transaksi dengan mata uang berbeda
/// perlu dijumlahkan bersama (mis. total saldo gabungan semua akun) --
/// tanpa ini, nilai USD akan ikut terjumlah mentah-mentah seakan-akan IDR.
///
/// [usdToIdrRate] boleh null (mis. kurs belum pernah diatur sama sekali);
/// dalam kasus itu nilai USD TIDAK dikonversi (dikembalikan apa adanya)
/// alih-alih mengembalikan 0 atau melempar error, supaya data tidak
/// terlihat hilang begitu saja -- UI yang menampilkan hasil agregasi
/// sebaiknya tetap memberi tahu pengguna bahwa kurs belum diatur.
double convertToIdr({
  required double amount,
  required String currencyCode,
  required double? usdToIdrRate,
}) {
  if (currencyCode == AppConstants.currencyUsd && usdToIdrRate != null) {
    return amount * usdToIdrRate;
  }
  return amount;
}
