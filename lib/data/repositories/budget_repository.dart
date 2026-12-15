import '../../core/database/app_database.dart';

class BudgetRepository {
  final AppDatabase _db;

  BudgetRepository(this._db);

  Stream<List<Budget>> watchAll() => _db.select(_db.budgets).watch();

  Future<void> setBudget(String categoryId, double amount) =>
      _db.into(_db.budgets).insertOnConflictUpdate(
            BudgetsCompanion.insert(categoryId: categoryId, amount: amount),
          );

  Future<void> clearBudget(String categoryId) =>
      (_db.delete(_db.budgets)..where((b) => b.categoryId.equals(categoryId)))
          .go();
}
