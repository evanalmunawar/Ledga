/// Konstanta global yang dipakai di seluruh aplikasi Ledga.
class AppConstants {
  AppConstants._();

  static const String appName = 'Ledga';
  static const String databaseName = 'ledga.db';

  /// Kode mata uang yang didukung pada versi awal.
  static const String currencyIdr = 'IDR';
  static const String currencyUsd = 'USD';

  static const List<String> supportedCurrencies = [
    currencyIdr,
    currencyUsd,
  ];
}

/// Jenis transaksi yang dicatat pengguna.
enum TransactionType {
  income,
  expense,
  transfer,
}

/// Jenis akun/dompet yang bisa dibuat pengguna.
enum AccountType {
  cash,
  bank,
  eWallet,
  other,
}

/// Jenis aset investasi yang didukung.
enum AssetType {
  stock,
  gold,
  bond,
  mutualFund,
}

/// Jenis lot investasi: beli atau jual.
enum LotType {
  buy,
  sell,
}

/// Jenis pergerakan kas pada akun investasi.
enum CashFlowType {
  transferIn,
  transferOut,
  buy,
  sell,
  dividend,
}

/// Jumlah lembar saham dalam satu lot, sesuai standar Bursa Efek Indonesia.
const int sharesPerLot = 100;
