import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/interest_math.dart';
import 'transaction_repository.dart';

class _Event {
  final DateTime date;
  final double delta;
  const _Event(this.date, this.delta);
}

/// Mencatat bunga otomatis untuk akun yang punya bunga (rate terisi).
///
/// Dipanggil saat aplikasi dibuka/resume. Semua periode yang sudah lewat
/// sejak terakhir dibayarkan dicatat satu per satu sebagai pemasukan
/// kategori "Bunga", bertanggal di akhir periode, lalu penanda
/// [Accounts.interestSettledUntil] dimajukan. Atomik supaya tidak dobel.
class InterestService {
  final AppDatabase _db;
  final TransactionRepository _transactions;
  final _uuid = const Uuid();

  InterestService(this._db, this._transactions);

  Future<void> creditDueInterest() => _db.transaction(() async {
        final today = dateOnly(DateTime.now());
        final accounts = await (_db.select(_db.accounts)
              ..where((a) =>
                  a.isArchived.equals(false) &
                  a.interestRate.isNotNull() &
                  a.interestSettledUntil.isNotNull()))
            .get();

        String? categoryId;

        for (final account in accounts) {
          final rate = account.interestRate;
          final settled = account.interestSettledUntil;
          if (rate == null || rate <= 0 || settled == null) continue;

          final frequency = account.interestFrequency ?? 'monthly';
          final tax = account.interestTaxPercent ?? 0;

          var cursor = dateOnly(settled);
          var boundary = nextInterestBoundary(cursor, frequency);
          if (boundary.isAfter(today)) continue; // belum ada periode yang selesai

          final events = await _loadEvents(account);
          var index = 0;
          var balance = account.initialBalance;
          double opening(DateTime day) {
            while (index < events.length && events[index].date.isBefore(day)) {
              balance += events[index].delta;
              index++;
            }
            return balance;
          }

          while (!boundary.isAfter(today)) {
            final net = roundForCurrency(
              netInterestForPeriod(
                start: cursor,
                end: boundary,
                ratePercent: rate,
                taxPercent: tax,
                taxFreeUpTo: account.interestTaxFreeUpTo,
                openingBalance: opening,
              ),
              account.currency,
            );

            if (net > 0) {
              categoryId ??= await _interestCategoryId();
              final date = boundary.subtract(const Duration(minutes: 1));
              await _transactions.addTransaction(
                id: _uuid.v4(),
                type: 'income',
                amount: net,
                accountId: account.id,
                categoryId: categoryId,
                note: 'Bunga ${(interestFrequencyLabels[frequency] ?? 'Bulanan').toLowerCase()} '
                    '${_plain(rate)}% per tahun',
                date: date,
              );
              // Bunga yang baru cair ikut menambah saldo periode berikutnya.
              events.add(_Event(date, net));
              events.sort((a, b) => a.date.compareTo(b.date));
            }

            cursor = boundary;
            boundary = nextInterestBoundary(cursor, frequency);
          }

          await (_db.update(_db.accounts)..where((a) => a.id.equals(account.id)))
              .write(AccountsCompanion(interestSettledUntil: Value(cursor)));
        }
      });

  Future<List<_Event>> _loadEvents(Account account) async {
    final rows = await (_db.select(_db.transactions)
          ..where((t) =>
              t.accountId.equals(account.id) | t.toAccountId.equals(account.id)))
        .get();
    final events = <_Event>[];
    for (final tx in rows) {
      if (tx.type == 'income' && tx.accountId == account.id) {
        events.add(_Event(tx.date, tx.amount));
      } else if (tx.type == 'expense' && tx.accountId == account.id) {
        events.add(_Event(tx.date, -tx.amount));
      } else if (tx.type == 'transfer') {
        if (tx.accountId == account.id) events.add(_Event(tx.date, -tx.amount));
        if (tx.toAccountId == account.id) events.add(_Event(tx.date, tx.amount));
      }
    }
    events.sort((a, b) => a.date.compareTo(b.date));
    return events;
  }

  /// Kategori pemasukan "Bunga"; dibuat otomatis jika belum ada.
  Future<String> _interestCategoryId() async {
    final existing = await (_db.select(_db.categories)
          ..where((c) => c.type.equals('income') & c.name.equals('Bunga')))
        .get();
    if (existing.isNotEmpty) return existing.first.id;
    final id = _uuid.v4();
    await _db.into(_db.categories).insert(CategoriesCompanion.insert(
          id: id,
          name: 'Bunga',
          type: 'income',
          iconName: const Value('payments'),
          colorValue: const Value(0xFF1FA971),
        ));
    return id;
  }

  String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
}
