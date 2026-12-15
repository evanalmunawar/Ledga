import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

/// Isian detail transaksi dari form. Semua opsional.
class TransactionDetailInput {
  final String? title;
  final String? subtitle;
  final String? externalId;
  final String? fromName;
  final String? fundSource;
  final String? acquirer;
  final double? fee;
  final String? merchant;
  final String? merchantPan;
  final String? customerPan;
  final String? terminalId;
  final String? referenceNumber;
  final List<MapEntry<String, String>> extra;

  const TransactionDetailInput({
    this.title,
    this.subtitle,
    this.externalId,
    this.fromName,
    this.fundSource,
    this.acquirer,
    this.fee,
    this.merchant,
    this.merchantPan,
    this.customerPan,
    this.terminalId,
    this.referenceNumber,
    this.extra = const [],
  });

  bool get isEmpty =>
      title == null &&
      subtitle == null &&
      externalId == null &&
      fromName == null &&
      fundSource == null &&
      acquirer == null &&
      fee == null &&
      merchant == null &&
      merchantPan == null &&
      customerPan == null &&
      terminalId == null &&
      referenceNumber == null &&
      extra.isEmpty;
}

class TransactionDetailRepository {
  final AppDatabase _db;

  TransactionDetailRepository(this._db);

  Stream<List<TransactionDetail>> watchAll() =>
      _db.select(_db.transactionDetails).watch();

  /// Menyimpan detail; jika semuanya kosong, baris detail dihapus.
  Future<void> save(String transactionId, TransactionDetailInput d) async {
    if (d.isEmpty) {
      await delete(transactionId);
      return;
    }
    await _db.into(_db.transactionDetails).insertOnConflictUpdate(
          TransactionDetailsCompanion(
            transactionId: Value(transactionId),
            title: Value(d.title),
            subtitle: Value(d.subtitle),
            externalId: Value(d.externalId),
            fromName: Value(d.fromName),
            fundSource: Value(d.fundSource),
            acquirer: Value(d.acquirer),
            fee: Value(d.fee),
            merchant: Value(d.merchant),
            merchantPan: Value(d.merchantPan),
            customerPan: Value(d.customerPan),
            terminalId: Value(d.terminalId),
            referenceNumber: Value(d.referenceNumber),
            extra: Value(encodeExtra(d.extra)),
          ),
        );
  }

  Future<void> delete(String transactionId) => (_db.delete(_db.transactionDetails)
        ..where((t) => t.transactionId.equals(transactionId)))
      .go();

  static String? encodeExtra(List<MapEntry<String, String>> extra) {
    if (extra.isEmpty) return null;
    return jsonEncode([
      for (final e in extra) {'label': e.key, 'value': e.value},
    ]);
  }

  static List<MapEntry<String, String>> decodeExtra(String? json) {
    if (json == null || json.isEmpty) return [];
    try {
      final list = jsonDecode(json) as List;
      return [
        for (final item in list)
          MapEntry(
            (item as Map)['label'] as String,
            item['value'] as String,
          ),
      ];
    } catch (_) {
      return [];
    }
  }
}
