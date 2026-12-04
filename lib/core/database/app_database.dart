import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'app_database.g.dart';

/// Database lokal utama Ledga, dibangun dengan Drift di atas SQLite.
///
/// Semua data disimpan 100% di perangkat pengguna -- tidak ada koneksi
/// jaringan yang dilakukan oleh lapisan database ini.
@DriftDatabase(tables: [
  Accounts,
  Categories,
  Transactions,
  InvestmentAccounts,
  Holdings,
  InvestmentLots,
  ValuationSnapshots,
  Dividends,
  InvestmentCashFlows,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            // Versi 2 menambahkan seluruh fitur investasi: akun investasi,
            // holding, lot pembelian/penjualan, snapshot valuasi, dan dividen.
            // Pengguna versi 1 (fitur dasar saja) tidak kehilangan data apa
            // pun -- tabel-tabel baru ini murni ditambahkan di sampingnya.
            await m.createTable(investmentAccounts);
            await m.createTable(holdings);
            await m.createTable(investmentLots);
            await m.createTable(valuationSnapshots);
            await m.createTable(dividends);
          }
          if (from < 3) {
            // Versi 3 menambahkan saldo kas akun investasi (InvestmentCashFlows)
            // dan mengubah struktur Dividends menjadi per-lembar dengan status
            // cair/terjadwal. Tabel dividends lama dibuat ulang dengan skema
            // baru -- aman karena fitur investasi masih tahap awal pengembangan
            // dan belum ada rilis publik yang bergantung pada skema lama.
            if (from >= 2) {
              await m.deleteTable('dividends');
              await m.createTable(dividends);
            }
            await m.createTable(investmentCashFlows);
          }
        },
      );

  static LazyDatabase _openConnection() {
    return LazyDatabase(() async {
      final dbFolder = await getApplicationDocumentsDirectory();
      final file = File(p.join(dbFolder.path, 'ledga.db'));
      return NativeDatabase.createInBackground(file);
    });
  }
}
