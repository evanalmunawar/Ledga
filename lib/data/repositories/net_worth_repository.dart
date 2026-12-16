import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/net_worth_math.dart';

class NetWorthRepository {
  final AppDatabase _db;

  NetWorthRepository(this._db);

  Stream<List<NetWorthSnapshot>> watchAll() => (_db.select(_db.netWorthSnapshots)
        ..orderBy([(s) => OrderingTerm.asc(s.day)]))
      .watch();

  /// Mencatat (atau memperbarui) snapshot hari [day].
  Future<void> record(DateTime day,
          {required double assets, required double liabilities}) =>
      _db.into(_db.netWorthSnapshots).insertOnConflictUpdate(
            NetWorthSnapshotsCompanion(
              day: Value(dayKey(day)),
              assets: Value(assets),
              liabilities: Value(liabilities),
              netWorth: Value(assets - liabilities),
            ),
          );
}
