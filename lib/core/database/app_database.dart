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
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 2;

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
