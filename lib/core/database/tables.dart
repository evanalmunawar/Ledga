import 'package:drift/drift.dart';

/// Tabel akun/dompet pengguna (kas, rekening bank, e-wallet, dll), dan
/// juga Kantong (sub-akun di dalam sebuah dompet, mirip fitur "Kantong"
/// Bank Jago).
///
/// Kantong disimpan sebagai baris Accounts biasa dengan [parentAccountId]
/// terisi -- ia mewarisi semua mekanisme akun biasa (saldo dihitung dari
/// transaksi, bisa jadi sumber/tujuan transaksi dan transfer, dst) tanpa
/// perlu tabel atau logic terpisah.
///
/// Sebuah dompet menentukan sekali untuk selamanya saat dibuat (lewat
/// [usesPockets]) apakah ia akan punya Kantong atau tidak -- pilihan ini
/// tidak bisa diubah setelah dompet dibuat, supaya tidak ada histori
/// transaksi yang jadi rancu induknya berubah:
/// - [usesPockets] false (default, mode lama): dompet biasa, saldo dan
///   transaksi nempel langsung padanya, TIDAK bisa punya Kantong.
/// - [usesPockets] true: dompet ini sendiri TIDAK PERNAH jadi tujuan
///   transaksi atau transfer (saldonya akan selalu nol, tidak dipakai).
///   Saat dibuat, sistem otomatis membuatkan satu Kantong bernama
///   "Kantong Utama" ([isMainPocket] true) di dalamnya, yang berperan
///   sebagai kantong default/pembayaran utama sebelum pengguna membuat
///   Kantong lain. Kantong Utama boleh diganti nama tapi tidak boleh
///   dihapus (lihat [isMainPocket]).
///
/// Aturan lain yang dijaga di level repository/UI (bukan di skema ini):
/// [parentAccountId] hanya boleh menunjuk ke dompet dengan usesPockets
/// true (tidak ada Kantong di dalam Kantong, dan dompet usesPockets false
/// tidak boleh punya Kantong sama sekali), dan hanya dompet biasa yang
/// boleh punya Kantong (akun investasi tidak punya konsep ini --
/// "kantong"-nya akun investasi adalah saldo kas RDN yang sudah ada,
/// ditampilkan ulang di UI, bukan baris Accounts baru).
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

  /// Jika terisi, akun ini adalah Kantong yang menempel ke dompet dengan
  /// id tersebut. Null berarti ini dompet biasa (bukan Kantong).
  TextColumn get parentAccountId => text().nullable().references(Accounts, #id)();

  /// Hanya relevan untuk dompet (parentAccountId null): true jika dompet
  /// ini memakai sistem Kantong (lihat dokumentasi kelas ini). Ditentukan
  /// sekali saat dompet dibuat, tidak bisa diubah setelahnya.
  BoolColumn get usesPockets => boolean().withDefault(const Constant(false))();

  /// Hanya relevan untuk Kantong (parentAccountId terisi): true jika ini
  /// adalah Kantong Utama yang dibuat otomatis saat dompet induknya
  /// dibuat. Kantong ini tidak boleh dihapus, hanya boleh diganti nama.
  BoolColumn get isMainPocket => boolean().withDefault(const Constant(false))();

  /// Nama lengkap pemilik rekening (opsional). Hanya diisi untuk akun
  /// selain kas/tunai; dompet dan Kantong boleh punya masing-masing.
  TextColumn get accountHolderName => text().nullable()();

  /// Nomor rekening / nomor akun e-wallet (opsional), disimpan sebagai teks
  /// supaya angka 0 di depan tidak hilang.
  TextColumn get accountNumber => text().nullable()();

  /// Bunga per tahun dalam persen (opsional). Hanya untuk akun yang menyimpan
  /// saldo (bukan dompet induk Kantong) dan bukan kas/tunai. Null = tanpa
  /// bunga otomatis (bunga tetap bisa dicatat manual sebagai pemasukan).
  RealColumn get interestRate => real().nullable()();

  /// daily | monthly | yearly. Hanya bermakna jika [interestRate] terisi.
  TextColumn get interestFrequency => text().nullable()();

  /// Pajak atas bunga dalam persen (opsional), dipotong dari bunga kotor.
  RealColumn get interestTaxPercent => real().nullable()();

  /// Pajak bunga hanya dipotong pada hari saat saldo akun ini di atas nilai
  /// ini (mis. 7500000). Null = pajak berlaku untuk semua saldo.
  RealColumn get interestTaxFreeUpTo => real().nullable()();

  /// Bunga sampai sebelum tanggal ini sudah dibayarkan; dihitung mulai
  /// tanggal ini. Null jika bunga otomatis tidak aktif.
  DateTimeColumn get interestSettledUntil => dateTime().nullable()();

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

/// Akun investasi (RDN/sekuritas), terpisah dari akun dompet biasa.
///
/// Satu akun investasi bisa menampung berbagai jenis aset sekaligus
/// (mis. saham ID, saham US, emas dalam satu akun sekuritas yang sama).
/// Average cost holding dihitung per akun investasi -- aset yang sama di
/// akun investasi berbeda dianggap holding yang terpisah.
class InvestmentAccounts extends Table {
  TextColumn get id => text()();

  /// Nama bebas untuk akun ini, mis. "Ajaib", "Stockbit".
  TextColumn get name => text().withLength(min: 1, max: 100)();

  /// Nama lengkap pemilik rekening, sesuai KTP/identitas di sekuritas.
  TextColumn get accountHolderName => text().withDefault(const Constant(''))();

  /// Nama penyedia/sekuritas, mis. "Stockbit Sekuritas", "Ajaib".
  TextColumn get providerName => text().withDefault(const Constant(''))();

  /// Nama bank tempat RDN (Rekening Dana Nasabah) berada, mis. "Bank Jago".
  TextColumn get rdnBankName => text().withDefault(const Constant(''))();

  /// Nomor rekening RDN.
  TextColumn get rdnAccountNumber => text().withDefault(const Constant(''))();

  IntColumn get colorValue => integer().withDefault(const Constant(0xFF2047C9))();

  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Satu holding = satu aset tertentu yang dipegang di satu akun investasi
/// tertentu. Mis. "BBCA di Stockbit" adalah satu holding, "BBCA di Ajaib"
/// adalah holding yang lain (terpisah, tidak digabung).
///
/// Kuantitas dan harga rata-rata (average cost) holding ini dihitung dari
/// seluruh [InvestmentLots] miliknya, bukan disimpan statis di sini --
/// supaya selalu konsisten dengan riwayat lot pembelian yang sebenarnya.
class Holdings extends Table {
  TextColumn get id => text()();

  TextColumn get investmentAccountId =>
      text().references(InvestmentAccounts, #id)();

  /// Jenis aset, disimpan sebagai string: stock | gold | bond | mutualFund
  TextColumn get assetType => text()();

  /// Nama/kode aset, mis. "BBCA", "Emas Antam", "ORI024", "Reksadana Pasar Uang XYZ".
  TextColumn get assetName => text().withLength(min: 1, max: 150)();

  /// Satuan kuantitas: lot (saham ID), share (saham US), gram (emas),
  /// unit (reksadana), lembar (obligasi).
  TextColumn get unit => text().withDefault(const Constant('unit'))();

  /// Mata uang harga aset ini, mis. IDR atau USD (relevan untuk saham US).
  TextColumn get currency => text().withDefault(const Constant('IDR'))();

  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Satu kali transaksi beli atau jual untuk sebuah holding.
///
/// Lot BELI menambah kuantitas holding; lot JUAL menguranginya. Average
/// cost holding dihitung dari seluruh lot beli yang kuantitasnya belum
/// habis terjual (metode FIFO sederhana saat menghitung sisa setelah jual).
@DataClassName('InvestmentLot')
class InvestmentLots extends Table {
  TextColumn get id => text()();

  TextColumn get holdingId => text().references(Holdings, #id)();

  /// Disimpan sebagai string: buy | sell
  TextColumn get lotType => text()();

  RealColumn get quantity => real()();

  /// Harga per unit saat transaksi ini (harga beli atau harga jual).
  RealColumn get pricePerUnit => real()();

  /// Biaya tambahan (broker fee, pajak transaksi, dll), opsional.
  RealColumn get fee => real().withDefault(const Constant(0))();

  /// Tanggal transaksi. Default ke saat pencatatan dibuat jika pengguna
  /// tidak mengisi tanggal spesifik (mis. untuk input histori lama).
  DateTimeColumn get date => dateTime().withDefault(currentDateAndTime)();

  TextColumn get note => text().withDefault(const Constant(''))();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Pencatatan nilai pasar suatu holding pada titik waktu tertentu
/// (mis. harga emas per gram bulan ini, harga saham BBCA hari ini).
///
/// Dicatat manual secara berkala oleh pengguna untuk melacak kenaikan/
/// penurunan nilai investasi dari waktu ke waktu.
class ValuationSnapshots extends Table {
  TextColumn get id => text()();

  TextColumn get holdingId => text().references(Holdings, #id)();

  /// Harga per unit pada tanggal pencatatan ini.
  RealColumn get pricePerUnit => real()();

  DateTimeColumn get date => dateTime().withDefault(currentDateAndTime)();

  TextColumn get note => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Pencatatan dividen/bunga/bagi hasil yang diterima dari sebuah holding.
///
/// Dividen dicatat per lembar/unit ([amountPerShare]); total yang diterima
/// dihitung otomatis dari kuantitas yang dipegang pada tanggal pencatatan.
/// [date] boleh di masa depan (dividen terjadwal/akan datang) -- jika
/// begitu, [isPaid] bernilai false sampai tanggalnya tiba, baru kemudian
/// otomatis ditandai cair dan dananya masuk ke saldo kas akun investasi
/// (lihat [InvestmentCashFlowRepository]/pengecekan saat aplikasi dibuka).
class Dividends extends Table {
  TextColumn get id => text()();

  TextColumn get holdingId => text().references(Holdings, #id)();

  /// Dividen per lembar/unit. Total diterima = amountPerShare * kuantitas
  /// yang dipegang pada tanggal pencatatan ini.
  RealColumn get amountPerShare => real()();

  /// Kuantitas yang dipegang saat dividen ini dicatat -- disimpan sebagai
  /// snapshot supaya totalnya tidak berubah walau holding berkurang/bertambah
  /// setelahnya.
  RealColumn get quantityAtRecord => real()();

  DateTimeColumn get date => dateTime().withDefault(currentDateAndTime)();

  /// true jika dividen ini sudah cair (masuk ke saldo kas akun investasi).
  /// Dividen dengan tanggal di masa depan dicatat false sampai tanggalnya
  /// tiba.
  BoolColumn get isPaid => boolean().withDefault(const Constant(true))();

  TextColumn get note => text().withDefault(const Constant(''))();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Satu pergerakan kas pada akun investasi (RDN): transfer masuk/keluar
/// dari/ke dompet biasa, pembelian aset (kas berkurang), penjualan aset
/// (kas bertambah), atau dividen cair (kas bertambah).
///
/// Saldo kas sebuah akun investasi dihitung dari seluruh baris di tabel
/// ini, bukan disimpan statis -- konsisten dengan cara saldo akun dompet
/// biasa dihitung dari [Transactions].
class InvestmentCashFlows extends Table {
  TextColumn get id => text()();

  TextColumn get investmentAccountId =>
      text().references(InvestmentAccounts, #id)();

  /// Disimpan sebagai string: transferIn | transferOut | buy | sell | dividend
  TextColumn get flowType => text()();

  /// Nilai pergerakan, selalu disimpan positif; arah (tambah/kurang saldo)
  /// ditentukan oleh [flowType] saat dihitung.
  RealColumn get amount => real()();

  /// Diisi untuk transferIn/transferOut ke/dari dompet biasa: akun dompet
  /// yang terlibat.
  TextColumn get relatedAccountId => text().nullable().references(Accounts, #id)();

  /// Diisi untuk transferIn/transferOut ke/dari akun investasi LAIN
  /// (RDN-ke-RDN): akun investasi lawan transfer ini. Baris cash flow
  /// untuk transfer RDN-ke-RDN selalu dicatat SEPASANG (satu transferOut
  /// di akun sumber, satu transferIn di akun tujuan), masing-masing
  /// menunjuk balik ke akun investasi lawannya lewat kolom ini.
  TextColumn get relatedInvestmentAccountId =>
      text().nullable().references(InvestmentAccounts, #id)();

  /// Diisi untuk buy/sell/dividend: lot atau dividen investasi yang memicu
  /// pergerakan kas ini, supaya bisa ditelusuri baliknya.
  TextColumn get relatedLotId => text().nullable().references(InvestmentLots, #id)();
  TextColumn get relatedDividendId => text().nullable().references(Dividends, #id)();

  DateTimeColumn get date => dateTime().withDefault(currentDateAndTime)();

  TextColumn get note => text().withDefault(const Constant(''))();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Template transaksi yang dicatat otomatis secara berkala.
@DataClassName('RecurringRule')
class RecurringRules extends Table {
  TextColumn get id => text()();

  /// income | expense
  TextColumn get type => text()();
  RealColumn get amount => real()();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get note => text().withDefault(const Constant(''))();

  /// weekly | monthly | yearly
  TextColumn get frequency => text()();
  DateTimeColumn get nextDate => dateTime()();

  /// Tanggal asli (1-31), supaya jadwal tanggal 31 tidak bergeser permanen
  /// setelah melewati bulan yang lebih pendek.
  IntColumn get anchorDay => integer()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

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


/// Anggaran bulanan per kategori pengeluaran. Opsional: kategori tanpa
/// baris di sini berarti tidak punya anggaran.
@DataClassName('Budget')
class Budgets extends Table {
  TextColumn get categoryId => text().references(Categories, #id)();
  RealColumn get amount => real()();

  @override
  Set<Column> get primaryKey => {categoryId};
}

/// Utang atau piutang.
///
/// [direction]: owed_by_me (saya berutang) | owed_to_me (orang berutang ke saya).
/// [kind]: personal (teman, keluarga, talangan) | formal (bank, pinjol).
/// [interestMethod]: none | flat | annuity.
@DataClassName('Debt')
class Debts extends Table {
  TextColumn get id => text()();
  TextColumn get direction => text()();
  TextColumn get kind => text()();
  TextColumn get name => text()();
  TextColumn get note => text().withDefault(const Constant(''))();
  RealColumn get principal => real()();
  TextColumn get interestMethod => text().withDefault(const Constant('none'))();

  /// Persen per tahun.
  RealColumn get interestRate => real().withDefault(const Constant(0))();
  IntColumn get tenorMonths => integer().nullable()();
  DateTimeColumn get startDate => dateTime()();

  /// Batas pelunasan untuk utang pribadi (opsional).
  DateTimeColumn get dueDate => dateTime().nullable()();

  /// Transaksi dompet saat dana diterima/diberikan (opsional, tanpa FK).
  TextColumn get transactionId => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('DebtPayment')
class DebtPayments extends Table {
  TextColumn get id => text()();
  TextColumn get debtId => text().references(Debts, #id)();
  RealColumn get amount => real()();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get transactionId => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Detail tambahan satu transaksi (seperti struk QRIS / e-wallet). Semua
/// kolom opsional: transaksi tanpa baris di sini hanya punya data dasar.
/// transactionId sengaja tanpa foreign key; baris yatim dibersihkan oleh
/// repository saat transaksi/akun dihapus.
@DataClassName('TransactionDetail')
class TransactionDetails extends Table {
  TextColumn get transactionId => text()();
  TextColumn get title => text().nullable()();
  TextColumn get subtitle => text().nullable()();

  /// ID transaksi dari pihak ketiga (bukan ID internal aplikasi).
  TextColumn get externalId => text().nullable()();
  TextColumn get fromName => text().nullable()();
  TextColumn get fundSource => text().nullable()();
  TextColumn get acquirer => text().nullable()();
  RealColumn get fee => real().nullable()();
  TextColumn get merchant => text().nullable()();
  TextColumn get merchantPan => text().nullable()();
  TextColumn get customerPan => text().nullable()();
  TextColumn get terminalId => text().nullable()();
  TextColumn get referenceNumber => text().nullable()();

  /// Field bebas buatan pengguna: JSON list of {"label":..., "value":...}.
  TextColumn get extra => text().nullable()();

  @override
  Set<Column> get primaryKey => {transactionId};
}

/// Target tabungan. Progres dihitung dari saldo [accountId] jika ditautkan
/// ke dompet/Kantong; kalau tidak, dari jumlah setoran manual di
/// [GoalContributions]. accountId sengaja tanpa foreign key: jika akunnya
/// dihapus, tautannya dikosongkan oleh repository.
@DataClassName('SavingsGoal')
class SavingsGoals extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  RealColumn get targetAmount => real()();
  DateTimeColumn get deadline => dateTime().nullable()();
  TextColumn get accountId => text().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Setoran manual ke target tabungan. Positif = menabung, negatif = menarik.
@DataClassName('GoalContribution')
class GoalContributions extends Table {
  TextColumn get id => text()();
  TextColumn get goalId => text().references(SavingsGoals, #id)();
  RealColumn get amount => real()();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Pengingat pajak/kewajiban berkala buatan pengguna (pajak kendaraan,
/// PBB, lapor SPT, dll.). Hanya pengingat: tidak mengubah saldo/transaksi.
@DataClassName('TaxReminder')
class TaxReminders extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  TextColumn get note => text().withDefault(const Constant(''))();

  /// Tanggal jatuh tempo (hari H).
  DateTimeColumn get dueDate => dateTime()();

  /// Ingatkan sekian hari sebelum jatuh tempo; 0 = tanpa pengingat awal.
  IntColumn get remindDaysBefore => integer().withDefault(const Constant(0))();

  /// Jika true, menandai selesai memajukan jatuh tempo setahun, bukan
  /// mengarsipkan pengingat.
  BoolColumn get repeatYearly => boolean().withDefault(const Constant(false))();
  BoolColumn get isDone => boolean().withDefault(const Constant(false))();
  DateTimeColumn get doneAt => dateTime().nullable()();

  /// Kunci unik (>= 10) untuk menurunkan ID notifikasi: key * 100 + n.
  IntColumn get notifKey => integer()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Snapshot harian kekayaan bersih (untuk grafik tren). Satu baris per hari;
/// dicatat otomatis saat aplikasi dipakai, jadi grafik terbentuk seiring waktu.
@DataClassName('NetWorthSnapshot')
class NetWorthSnapshots extends Table {
  /// Format yyyy-MM-dd.
  TextColumn get day => text()();
  RealColumn get assets => real()();
  RealColumn get liabilities => real()();
  RealColumn get netWorth => real()();

  @override
  Set<Column> get primaryKey => {day};
}
