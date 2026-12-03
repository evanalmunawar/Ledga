import 'package:drift/drift.dart';

/// Tabel akun/dompet pengguna (kas, rekening bank, e-wallet, dll).
class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 100)();

  /// Disimpan sebagai string: cash | bank | eWallet | other
  TextColumn get type => text()();

  /// Kode mata uang akun ini, mis. IDR atau USD.
  TextColumn get currency => text().withDefault(const Constant('IDR'))();

  /// Saldo awal saat akun pertama kali dibuat (dalam satuan terkecil, mis. rupiah penuh).
  RealColumn get initialBalance => real().withDefault(const Constant(0))();

  /// Warna untuk tampilan (disimpan sebagai nilai ARGB integer).
  IntColumn get colorValue => integer().withDefault(const Constant(0xFF2047C9))();

  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Tabel kategori transaksi (mis. Makanan, Transportasi, Gaji, dll).
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 100)();

  /// Disimpan sebagai string: income | expense
  TextColumn get type => text()();

  /// Nama ikon (merujuk ke IconData yang dipetakan di kode UI).
  TextColumn get iconName => text().withDefault(const Constant('category'))();

  IntColumn get colorValue => integer().withDefault(const Constant(0xFF2047C9))();

  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Tabel transaksi utama: pemasukan, pengeluaran, dan transfer antar akun.
///
/// Nama kelas data digenerate dengan nama `LedgerEntry` (bukan nama
/// default "Transaction") untuk menghindari potensi ambiguitas dengan
/// istilah `transaction` yang juga dipakai Drift secara internal untuk
/// operasi atomic database (lihat drift.simonbinder.eu/docs/transactions).
@DataClassName('LedgerEntry')
class Transactions extends Table {
  TextColumn get id => text()();

  /// Disimpan sebagai string: income | expense | transfer
  TextColumn get type => text()();

  RealColumn get amount => real()();

  TextColumn get accountId => text().references(Accounts, #id)();

  /// Hanya diisi untuk transaksi bertipe transfer (akun tujuan).
  TextColumn get toAccountId => text().nullable().references(Accounts, #id)();

  TextColumn get categoryId => text().nullable().references(Categories, #id)();

  TextColumn get note => text().withDefault(const Constant(''))();

  DateTimeColumn get date => dateTime()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
