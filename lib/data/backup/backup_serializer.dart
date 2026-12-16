import 'package:drift/drift.dart' as drift;

import '../../core/database/app_database.dart';
import 'card_info_store.dart';
import 'quick_template_store.dart';
import 'receipt_store.dart';

/// Versi format data backup. Dinaikkan setiap kali struktur JSON backup
/// berubah, supaya proses import bisa mendeteksi dan menolak file dari
/// versi yang tidak didukung alih-alih gagal secara diam-diam.
const int backupFormatVersion = 1;

/// Mengubah seluruh isi database Ledga menjadi satu struktur JSON (Map),
/// dan sebaliknya mengembalikan JSON tersebut menjadi baris-baris siap
/// insert ke database.
///
/// Dipisah dari proses enkripsi ([BackupCrypto]) dan I/O file
/// ([BackupRepository]) supaya masing-masing bagian mudah diuji dan
/// dipahami secara terpisah.
class BackupSerializer {
  /// Mengambil seluruh data dari [db] dan menyusunnya menjadi satu Map
  /// yang siap di-encode sebagai JSON.
  Future<Map<String, dynamic>> exportToJson(AppDatabase db,
      {bool includeMedia = true}) async {
    final accounts = await db.select(db.accounts).get();
    final categories = await db.select(db.categories).get();
    final transactions = await db.select(db.transactions).get();
    final investmentAccounts = await db.select(db.investmentAccounts).get();
    final holdings = await db.select(db.holdings).get();
    final investmentLots = await db.select(db.investmentLots).get();
    final valuationSnapshots = await db.select(db.valuationSnapshots).get();
    final dividends = await db.select(db.dividends).get();
    final investmentCashFlows = await db.select(db.investmentCashFlows).get();

    final recurringRules = await db.select(db.recurringRules).get();
    final budgets = await db.select(db.budgets).get();
    final transactionDetails = await db.select(db.transactionDetails).get();
    final debts = await db.select(db.debts).get();
    final savingsGoals = await db.select(db.savingsGoals).get();
    final goalContributions = await db.select(db.goalContributions).get();
    final taxReminders = await db.select(db.taxReminders).get();
    final netWorthSnapshots = await db.select(db.netWorthSnapshots).get();
    final debtPayments = await db.select(db.debtPayments).get();

    return {
      'formatVersion': backupFormatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'appName': 'Ledga',
      'data': {
        'accounts': accounts.map(_accountToJson).toList(),
        'categories': categories.map(_categoryToJson).toList(),
        'transactions': transactions.map(_transactionToJson).toList(),
        'investmentAccounts': investmentAccounts.map(_investmentAccountToJson).toList(),
        'holdings': holdings.map(_holdingToJson).toList(),
        'investmentLots': investmentLots.map(_investmentLotToJson).toList(),
        'valuationSnapshots': valuationSnapshots.map(_valuationToJson).toList(),
        'dividends': dividends.map(_dividendToJson).toList(),
        'investmentCashFlows': investmentCashFlows.map(_cashFlowToJson).toList(),
        'recurringRules': recurringRules.map((r) => r.toJson()).toList(),
        'budgets': budgets.map((r) => r.toJson()).toList(),
        'transactionDetails': transactionDetails.map((r) => r.toJson()).toList(),
        'debts': debts.map((r) => r.toJson()).toList(),
        'savingsGoals': savingsGoals.map((r) => r.toJson()).toList(),
        'goalContributions': goalContributions.map((r) => r.toJson()).toList(),
        'taxReminders': taxReminders.map((r) => r.toJson()).toList(),
        if (includeMedia)
        'receipts': await ReceiptStore.export(
            (await db.select(db.transactions).get()).map((t) => t.id)),
        'cardInfo': await CardInfoStore.load(),
        'quickTemplates': await QuickTemplateStore.load(),
        'netWorthSnapshots': netWorthSnapshots.map((r) => r.toJson()).toList(),
        'debtPayments': debtPayments.map((r) => r.toJson()).toList(),
      },
    };
  }

  /// Menghapus SELURUH data yang ada di [db] lalu mengisinya kembali dari
  /// [json] (hasil [exportToJson] sebelumnya, dari file backup yang sudah
  /// berhasil didekripsi). Ini operasi REPLACE TOTAL, bukan merge -- sesuai
  /// keputusan bahwa import akan menimpa seluruh data yang ada saat ini.
  ///
  /// Melempar [BackupFormatException] jika [json] bukan format backup
  /// Ledga yang valid atau versinya tidak didukung.
  Future<void> importFromJson(AppDatabase db, Map<String, dynamic> json) async {
    if (json['appName'] != 'Ledga') {
      throw BackupFormatException('File ini bukan file backup Ledga.');
    }
    final version = json['formatVersion'];
    if (version is! int || version > backupFormatVersion) {
      throw BackupFormatException(
        'Versi format backup ini tidak didukung oleh aplikasi versi ini.',
      );
    }

    final data = json['data'];
    if (data is! Map<String, dynamic>) {
      throw BackupFormatException('Struktur file backup tidak valid.');
    }

    await db.transaction(() async {
      // Urutan hapus: dari tabel yang paling "bergantung" (punya foreign
      // key ke tabel lain) ke yang paling independen, supaya tidak
      // melanggar foreign key constraint di tengah proses.
      await db.delete(db.netWorthSnapshots).go();
      await db.delete(db.taxReminders).go();
      await db.delete(db.goalContributions).go();
      await db.delete(db.savingsGoals).go();
      await db.delete(db.transactionDetails).go();
      await db.delete(db.debtPayments).go();
      await db.delete(db.debts).go();
      await db.delete(db.budgets).go();
      await db.delete(db.recurringRules).go();
      await db.delete(db.investmentCashFlows).go();
      await db.delete(db.dividends).go();
      await db.delete(db.valuationSnapshots).go();
      await db.delete(db.investmentLots).go();
      await db.delete(db.holdings).go();
      await db.delete(db.investmentAccounts).go();
      await db.delete(db.transactions).go();
      await db.delete(db.categories).go();
      await db.delete(db.accounts).go();

      // Urutan insert: kebalikan dari hapus, dari yang paling independen
      // dulu, supaya foreign key yang dirujuk sudah ada saat baris
      // turunannya dimasukkan.
      for (final row in _asList(data['accounts'])) {
        await db.into(db.accounts).insert(_accountFromJson(row));
      }
      for (final row in _asList(data['categories'])) {
        await db.into(db.categories).insert(_categoryFromJson(row));
      }
      for (final row in _asList(data['transactions'])) {
        await db.into(db.transactions).insert(_transactionFromJson(row));
      }
      // Backup lama tidak punya kunci ini; _asList mengembalikan list kosong.
      for (final row in _asList(data['transactionDetails'])) {
        await db.into(db.transactionDetails).insert(TransactionDetail.fromJson(row));
      }
      for (final row in _asList(data['investmentAccounts'])) {
        await db.into(db.investmentAccounts).insert(_investmentAccountFromJson(row));
      }
      for (final row in _asList(data['holdings'])) {
        await db.into(db.holdings).insert(_holdingFromJson(row));
      }
      for (final row in _asList(data['investmentLots'])) {
        await db.into(db.investmentLots).insert(_investmentLotFromJson(row));
      }
      for (final row in _asList(data['valuationSnapshots'])) {
        await db.into(db.valuationSnapshots).insert(_valuationFromJson(row));
      }
      for (final row in _asList(data['dividends'])) {
        await db.into(db.dividends).insert(_dividendFromJson(row));
      }
      for (final row in _asList(data['investmentCashFlows'])) {
        await db.into(db.investmentCashFlows).insert(_cashFlowFromJson(row));
      }
      // Backup lama tidak punya kunci ini; _asList mengembalikan list kosong.
      for (final row in _asList(data['recurringRules'])) {
        await db.into(db.recurringRules).insert(RecurringRule.fromJson(row));
      }
      for (final row in _asList(data['budgets'])) {
        await db.into(db.budgets).insert(Budget.fromJson(row));
      }
      for (final row in _asList(data['netWorthSnapshots'])) {
        await db.into(db.netWorthSnapshots).insert(NetWorthSnapshot.fromJson(row));
      }
      for (final row in _asList(data['taxReminders'])) {
        await db.into(db.taxReminders).insert(TaxReminder.fromJson(row));
      }
      for (final row in _asList(data['savingsGoals'])) {
        await db.into(db.savingsGoals).insert(SavingsGoal.fromJson(row));
      }
      for (final row in _asList(data['goalContributions'])) {
        await db.into(db.goalContributions).insert(GoalContribution.fromJson(row));
      }
      for (final row in _asList(data['debts'])) {
        await db.into(db.debts).insert(Debt.fromJson(row));
      }
      for (final row in _asList(data['debtPayments'])) {
        await db.into(db.debtPayments).insert(DebtPayment.fromJson(row));
      }
    });

    if (data['receipts'] is Map<String, dynamic>) {
      await ReceiptStore.restore(data['receipts'] as Map<String, dynamic>);
    }

    if (data['cardInfo'] is Map<String, dynamic>) {
      await CardInfoStore.save(data['cardInfo'] as Map<String, dynamic>);
    }

    // Backup lama tidak punya kunci ini: template yang ada dibiarkan.
    if (data['quickTemplates'] is List) {
      await QuickTemplateStore.save(_asList(data['quickTemplates']).toList());
    }
  }

  List<Map<String, dynamic>> _asList(dynamic value) {
    if (value is! List) return [];
    return value.cast<Map<String, dynamic>>();
  }

  // --- Accounts ---

  Map<String, dynamic> _accountToJson(Account a) => {
        'id': a.id,
        'name': a.name,
        'type': a.type,
        'currency': a.currency,
        'initialBalance': a.initialBalance,
        'colorValue': a.colorValue,
        'parentAccountId': a.parentAccountId,
        'usesPockets': a.usesPockets,
        'isMainPocket': a.isMainPocket,
        'accountHolderName': a.accountHolderName,
        'accountNumber': a.accountNumber,
        'interestRate': a.interestRate,
        'interestFrequency': a.interestFrequency,
        'interestTaxPercent': a.interestTaxPercent,
        'interestTaxFreeUpTo': a.interestTaxFreeUpTo,
        'interestSettledUntil': a.interestSettledUntil?.toIso8601String(),
        'isArchived': a.isArchived,
        'createdAt': a.createdAt.toIso8601String(),
      };

  AccountsCompanion _accountFromJson(Map<String, dynamic> j) => AccountsCompanion.insert(
        id: j['id'] as String,
        name: j['name'] as String,
        type: j['type'] as String,
        currency: drift.Value(j['currency'] as String),
        initialBalance: drift.Value((j['initialBalance'] as num).toDouble()),
        colorValue: drift.Value(j['colorValue'] as int),
        // parentAccountId, usesPockets, dan isMainPocket ditambahkan di
        // versi backup yang lebih baru (fitur Kantong). Backup lama tidak
        // punya field ini sama sekali -- diperlakukan sebagai null/false
        // (dompet biasa tanpa Kantong), bukan error, supaya backup lama
        // tetap bisa diimpor dengan aman.
        parentAccountId: drift.Value(j['parentAccountId'] as String?),
        usesPockets: drift.Value(j['usesPockets'] as bool? ?? false),
        isMainPocket: drift.Value(j['isMainPocket'] as bool? ?? false),
        // Backup lama tidak punya dua field ini -> null.
        accountHolderName: drift.Value(j['accountHolderName'] as String?),
        accountNumber: drift.Value(j['accountNumber'] as String?),
        // Field bunga: backup lama tidak punya -> null (bunga nonaktif).
        interestRate: drift.Value((j['interestRate'] as num?)?.toDouble()),
        interestFrequency: drift.Value(j['interestFrequency'] as String?),
        interestTaxPercent: drift.Value((j['interestTaxPercent'] as num?)?.toDouble()),
        interestTaxFreeUpTo: drift.Value((j['interestTaxFreeUpTo'] as num?)?.toDouble()),
        interestSettledUntil: drift.Value(j['interestSettledUntil'] == null
            ? null
            : DateTime.parse(j['interestSettledUntil'] as String)),
        isArchived: drift.Value(j['isArchived'] as bool),
        createdAt: drift.Value(DateTime.parse(j['createdAt'] as String)),
      );

  // --- Categories ---

  Map<String, dynamic> _categoryToJson(Category c) => {
        'id': c.id,
        'name': c.name,
        'type': c.type,
        'iconName': c.iconName,
        'colorValue': c.colorValue,
        'isDefault': c.isDefault,
      };

  CategoriesCompanion _categoryFromJson(Map<String, dynamic> j) => CategoriesCompanion.insert(
        id: j['id'] as String,
        name: j['name'] as String,
        type: j['type'] as String,
        iconName: drift.Value(j['iconName'] as String),
        colorValue: drift.Value(j['colorValue'] as int),
        isDefault: drift.Value(j['isDefault'] as bool),
      );

  // --- Transactions (LedgerEntry) ---

  Map<String, dynamic> _transactionToJson(LedgerEntry t) => {
        'id': t.id,
        'type': t.type,
        'amount': t.amount,
        'accountId': t.accountId,
        'toAccountId': t.toAccountId,
        'categoryId': t.categoryId,
        'note': t.note,
        'date': t.date.toIso8601String(),
        'createdAt': t.createdAt.toIso8601String(),
      };

  TransactionsCompanion _transactionFromJson(Map<String, dynamic> j) =>
      TransactionsCompanion.insert(
        id: j['id'] as String,
        type: j['type'] as String,
        amount: (j['amount'] as num).toDouble(),
        accountId: j['accountId'] as String,
        toAccountId: drift.Value(j['toAccountId'] as String?),
        categoryId: drift.Value(j['categoryId'] as String?),
        note: drift.Value(j['note'] as String),
        date: DateTime.parse(j['date'] as String),
        createdAt: drift.Value(DateTime.parse(j['createdAt'] as String)),
      );

  // --- Investment Accounts ---

  Map<String, dynamic> _investmentAccountToJson(InvestmentAccount a) => {
        'id': a.id,
        'name': a.name,
        'accountHolderName': a.accountHolderName,
        'providerName': a.providerName,
        'rdnBankName': a.rdnBankName,
        'rdnAccountNumber': a.rdnAccountNumber,
        'colorValue': a.colorValue,
        'isArchived': a.isArchived,
        'createdAt': a.createdAt.toIso8601String(),
      };

  InvestmentAccountsCompanion _investmentAccountFromJson(Map<String, dynamic> j) =>
      InvestmentAccountsCompanion.insert(
        id: j['id'] as String,
        name: j['name'] as String,
        accountHolderName: drift.Value(j['accountHolderName'] as String),
        providerName: drift.Value(j['providerName'] as String),
        rdnBankName: drift.Value(j['rdnBankName'] as String),
        rdnAccountNumber: drift.Value(j['rdnAccountNumber'] as String),
        colorValue: drift.Value(j['colorValue'] as int),
        isArchived: drift.Value(j['isArchived'] as bool),
        createdAt: drift.Value(DateTime.parse(j['createdAt'] as String)),
      );

  // --- Holdings ---

  Map<String, dynamic> _holdingToJson(Holding h) => {
        'id': h.id,
        'investmentAccountId': h.investmentAccountId,
        'assetType': h.assetType,
        'assetName': h.assetName,
        'unit': h.unit,
        'currency': h.currency,
        'isArchived': h.isArchived,
        'createdAt': h.createdAt.toIso8601String(),
      };

  HoldingsCompanion _holdingFromJson(Map<String, dynamic> j) => HoldingsCompanion.insert(
        id: j['id'] as String,
        investmentAccountId: j['investmentAccountId'] as String,
        assetType: j['assetType'] as String,
        assetName: j['assetName'] as String,
        unit: drift.Value(j['unit'] as String),
        currency: drift.Value(j['currency'] as String),
        isArchived: drift.Value(j['isArchived'] as bool),
        createdAt: drift.Value(DateTime.parse(j['createdAt'] as String)),
      );

  // --- Investment Lots ---

  Map<String, dynamic> _investmentLotToJson(InvestmentLot l) => {
        'id': l.id,
        'holdingId': l.holdingId,
        'lotType': l.lotType,
        'quantity': l.quantity,
        'pricePerUnit': l.pricePerUnit,
        'fee': l.fee,
        'date': l.date.toIso8601String(),
        'note': l.note,
        'createdAt': l.createdAt.toIso8601String(),
      };

  InvestmentLotsCompanion _investmentLotFromJson(Map<String, dynamic> j) =>
      InvestmentLotsCompanion.insert(
        id: j['id'] as String,
        holdingId: j['holdingId'] as String,
        lotType: j['lotType'] as String,
        quantity: (j['quantity'] as num).toDouble(),
        pricePerUnit: (j['pricePerUnit'] as num).toDouble(),
        fee: drift.Value((j['fee'] as num).toDouble()),
        date: drift.Value(DateTime.parse(j['date'] as String)),
        note: drift.Value(j['note'] as String),
        createdAt: drift.Value(DateTime.parse(j['createdAt'] as String)),
      );

  // --- Valuation Snapshots ---

  Map<String, dynamic> _valuationToJson(ValuationSnapshot v) => {
        'id': v.id,
        'holdingId': v.holdingId,
        'pricePerUnit': v.pricePerUnit,
        'date': v.date.toIso8601String(),
        'note': v.note,
      };

  ValuationSnapshotsCompanion _valuationFromJson(Map<String, dynamic> j) =>
      ValuationSnapshotsCompanion.insert(
        id: j['id'] as String,
        holdingId: j['holdingId'] as String,
        pricePerUnit: (j['pricePerUnit'] as num).toDouble(),
        date: drift.Value(DateTime.parse(j['date'] as String)),
        note: drift.Value(j['note'] as String),
      );

  // --- Dividends ---

  Map<String, dynamic> _dividendToJson(Dividend d) => {
        'id': d.id,
        'holdingId': d.holdingId,
        'amountPerShare': d.amountPerShare,
        'quantityAtRecord': d.quantityAtRecord,
        'date': d.date.toIso8601String(),
        'isPaid': d.isPaid,
        'note': d.note,
        'createdAt': d.createdAt.toIso8601String(),
      };

  DividendsCompanion _dividendFromJson(Map<String, dynamic> j) => DividendsCompanion.insert(
        id: j['id'] as String,
        holdingId: j['holdingId'] as String,
        amountPerShare: (j['amountPerShare'] as num).toDouble(),
        quantityAtRecord: (j['quantityAtRecord'] as num).toDouble(),
        date: drift.Value(DateTime.parse(j['date'] as String)),
        isPaid: drift.Value(j['isPaid'] as bool),
        note: drift.Value(j['note'] as String),
        createdAt: drift.Value(DateTime.parse(j['createdAt'] as String)),
      );

  // --- Investment Cash Flows ---

  Map<String, dynamic> _cashFlowToJson(InvestmentCashFlow c) => {
        'id': c.id,
        'investmentAccountId': c.investmentAccountId,
        'flowType': c.flowType,
        'amount': c.amount,
        'relatedAccountId': c.relatedAccountId,
        'relatedInvestmentAccountId': c.relatedInvestmentAccountId,
        'relatedLotId': c.relatedLotId,
        'relatedDividendId': c.relatedDividendId,
        'date': c.date.toIso8601String(),
        'note': c.note,
        'createdAt': c.createdAt.toIso8601String(),
      };

  InvestmentCashFlowsCompanion _cashFlowFromJson(Map<String, dynamic> j) =>
      InvestmentCashFlowsCompanion.insert(
        id: j['id'] as String,
        investmentAccountId: j['investmentAccountId'] as String,
        flowType: j['flowType'] as String,
        amount: (j['amount'] as num).toDouble(),
        relatedAccountId: drift.Value(j['relatedAccountId'] as String?),
        // relatedInvestmentAccountId ditambahkan di versi backup yang
        // lebih baru (fitur transfer antar akun investasi). Backup lama
        // tidak punya field ini -- diperlakukan sebagai null, aman untuk
        // backward compatibility.
        relatedInvestmentAccountId: drift.Value(j['relatedInvestmentAccountId'] as String?),
        relatedLotId: drift.Value(j['relatedLotId'] as String?),
        relatedDividendId: drift.Value(j['relatedDividendId'] as String?),
        date: drift.Value(DateTime.parse(j['date'] as String)),
        note: drift.Value(j['note'] as String),
        createdAt: drift.Value(DateTime.parse(j['createdAt'] as String)),
      );
}

/// Dilempar saat file backup yang diimpor tidak berformat/berversi valid,
/// setelah berhasil didekripsi (jika terenkripsi). Pesan di dalamnya aman
/// ditampilkan langsung ke pengguna.
class BackupFormatException implements Exception {
  final String message;
  BackupFormatException(this.message);

  @override
  String toString() => message;
}
