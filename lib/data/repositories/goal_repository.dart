import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';

class GoalRepository {
  final AppDatabase _db;
  final _uuid = const Uuid();

  GoalRepository(this._db);

  Stream<List<SavingsGoal>> watchGoals() => (_db.select(_db.savingsGoals)
        ..orderBy([(g) => OrderingTerm.asc(g.createdAt)]))
      .watch();

  Stream<List<GoalContribution>> watchAllContributions() =>
      _db.select(_db.goalContributions).watch();

  Stream<List<GoalContribution>> watchContributions(String goalId) =>
      (_db.select(_db.goalContributions)
            ..where((c) => c.goalId.equals(goalId))
            ..orderBy([(c) => OrderingTerm.desc(c.date)]))
          .watch();

  /// Membuat target baru ([id] null) atau memperbarui yang sudah ada.
  Future<void> saveGoal({
    String? id,
    required String name,
    required double targetAmount,
    DateTime? deadline,
    String? accountId,
    String note = '',
  }) =>
      _db.into(_db.savingsGoals).insertOnConflictUpdate(
            SavingsGoalsCompanion(
              id: Value(id ?? _uuid.v4()),
              name: Value(name),
              targetAmount: Value(targetAmount),
              deadline: Value(deadline),
              accountId: Value(accountId),
              note: Value(note),
            ),
          );

  Future<void> addContribution({
    required String goalId,
    required double amount,
    required DateTime date,
    String note = '',
  }) =>
      _db.into(_db.goalContributions).insert(
            GoalContributionsCompanion.insert(
              id: _uuid.v4(),
              goalId: goalId,
              amount: amount,
              date: date,
              note: Value(note),
            ),
          );

  Future<void> deleteContribution(String id) =>
      (_db.delete(_db.goalContributions)..where((c) => c.id.equals(id))).go();

  Future<void> deleteGoal(String id) => _db.transaction(() async {
        await (_db.delete(_db.goalContributions)..where((c) => c.goalId.equals(id)))
            .go();
        await (_db.delete(_db.savingsGoals)..where((g) => g.id.equals(id))).go();
      });
}
