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
@DriftDatabase(tables: [Accounts, Categories, Transactions])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  static LazyDatabase _openConnection() {
    return LazyDatabase(() async {
      final dbFolder = await getApplicationDocumentsDirectory();
      final file = File(p.join(dbFolder.path, 'ledga.db'));
      return NativeDatabase.createInBackground(file);
    });
  }
}
