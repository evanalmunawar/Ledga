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
  RecurringRules,
  Budgets,
  Debts,
  DebtPayments,
  TransactionDetails,
  SavingsGoals,
  GoalContributions,
  TaxReminders,
  NetWorthSnapshots,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 15;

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
          if (from < 4) {
            // Versi 4 menambahkan fitur Kantong (sub-akun di dalam sebuah
            // dompet, mirip Bank Jago): kolom baru parentAccountId pada
            // tabel Accounts yang sudah ada. Akun yang sudah ada otomatis
            // bernilai null (bukan Kantong), tidak ada data yang hilang.
            await m.addColumn(accounts, accounts.parentAccountId);
          }
          if (from < 5) {
            // Versi 5 menambahkan dukungan transfer antar akun investasi
            // (RDN-ke-RDN): kolom baru relatedInvestmentAccountId pada
            // InvestmentCashFlows yang sudah ada.
            await m.addColumn(
              investmentCashFlows,
              investmentCashFlows.relatedInvestmentAccountId,
            );
          }
          if (from < 6) {
            // Versi 6 menambahkan pilihan "Pakai Kantong?" saat dompet
            // dibuat: kolom baru usesPockets (default false, mode lama
            // tetap berjalan seperti sebelumnya) dan isMainPocket pada
            // Accounts yang sudah ada. Dompet lama semuanya usesPockets
            // false secara default -- tidak ada migrasi data Kantong
            // otomatis untuk dompet yang sudah ada.
            await m.addColumn(accounts, accounts.usesPockets);
            await m.addColumn(accounts, accounts.isMainPocket);
          }
          if (from < 7) {
            // Versi 7: transaksi berulang.
            await m.createTable(recurringRules);
          }
          if (from < 8) {
            // Versi 8: anggaran per kategori, utang & piutang.
            await m.createTable(budgets);
            await m.createTable(debts);
            await m.createTable(debtPayments);
          }
          if (from < 9) {
            // Versi 9: detail tambahan transaksi (judul, merchant, dll.).
            await m.createTable(transactionDetails);
          }
          if (from < 10) {
            // Versi 10: nama lengkap & nomor rekening opsional pada akun.
            await m.addColumn(accounts, accounts.accountHolderName);
            await m.addColumn(accounts, accounts.accountNumber);
          }
          if (from < 11) {
            // Versi 11: target tabungan.
            await m.createTable(savingsGoals);
            await m.createTable(goalContributions);
          }
          if (from < 12) {
            // Versi 12: bunga otomatis pada akun.
            await m.addColumn(accounts, accounts.interestRate);
            await m.addColumn(accounts, accounts.interestFrequency);
            await m.addColumn(accounts, accounts.interestTaxPercent);
            await m.addColumn(accounts, accounts.interestSettledUntil);
          }
          if (from < 13) {
            // Versi 13: batas saldo bebas pajak bunga.
            await m.addColumn(accounts, accounts.interestTaxFreeUpTo);
          }
          if (from < 14) {
            // Versi 14: pengingat pajak.
            await m.createTable(taxReminders);
          }
          if (from < 15) {
            // Versi 15: riwayat snapshot kekayaan bersih.
            await m.createTable(netWorthSnapshots);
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
