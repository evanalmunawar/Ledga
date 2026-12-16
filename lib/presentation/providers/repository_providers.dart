import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/backup/backup_repository.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/budget_repository.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/repositories/debt_repository.dart';
import '../../data/reminders/notification_service.dart';
import '../../data/reminders/reminder_coordinator.dart';
import '../../data/reminders/reminder_settings.dart';
import '../../data/repositories/goal_repository.dart';
import '../../data/repositories/interest_service.dart';
import '../../data/repositories/dividend_maturity_checker.dart';
import '../../data/repositories/holding_repository.dart';
import '../../data/repositories/investment_account_repository.dart';
import '../../data/repositories/investment_transfer_service.dart';
import '../../data/repositories/recurring_repository.dart';
import '../../data/repositories/net_worth_repository.dart';
import '../../data/repositories/tax_reminder_repository.dart';
import '../../data/repositories/transaction_detail_repository.dart';
import '../../data/repositories/transaction_repository.dart';
import '../../data/repositories/universal_transfer_service.dart';
import 'database_provider.dart';

final transactionDetailRepositoryProvider =
    Provider<TransactionDetailRepository>((ref) {
  return TransactionDetailRepository(ref.watch(databaseProvider));
});

final interestServiceProvider = Provider<InterestService>((ref) {
  return InterestService(
    ref.watch(databaseProvider),
    ref.watch(transactionRepositoryProvider),
  );
});

final netWorthRepositoryProvider = Provider<NetWorthRepository>((ref) {
  return NetWorthRepository(ref.watch(databaseProvider));
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

final reminderSettingsProvider = Provider<ReminderSettings>((ref) {
  return ReminderSettings();
});

final taxReminderRepositoryProvider = Provider<TaxReminderRepository>((ref) {
  return TaxReminderRepository(ref.watch(databaseProvider));
});

final reminderCoordinatorProvider = Provider<ReminderCoordinator>((ref) {
  return ReminderCoordinator(
    ref.watch(notificationServiceProvider),
    ref.watch(reminderSettingsProvider),
    ref.watch(taxReminderRepositoryProvider),
    ref.watch(databaseProvider),
  );
});

final goalRepositoryProvider = Provider<GoalRepository>((ref) {
  return GoalRepository(ref.watch(databaseProvider));
});

final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return BudgetRepository(ref.watch(databaseProvider));
});

final debtRepositoryProvider = Provider<DebtRepository>((ref) {
  return DebtRepository(
    ref.watch(databaseProvider),
    ref.watch(transactionRepositoryProvider),
  );
});

final recurringRepositoryProvider = Provider<RecurringRepository>((ref) {
  return RecurringRepository(
    ref.watch(databaseProvider),
    ref.watch(transactionRepositoryProvider),
  );
});

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return AccountRepository(ref.watch(databaseProvider));
});

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(databaseProvider));
});

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.watch(databaseProvider));
});

final investmentAccountRepositoryProvider =
    Provider<InvestmentAccountRepository>((ref) {
  return InvestmentAccountRepository(ref.watch(databaseProvider));
});

final holdingRepositoryProvider = Provider<HoldingRepository>((ref) {
  return HoldingRepository(ref.watch(databaseProvider));
});

final investmentTransferServiceProvider = Provider<InvestmentTransferService>((ref) {
  return InvestmentTransferService(
    ref.watch(databaseProvider),
    ref.watch(transactionRepositoryProvider),
    ref.watch(investmentAccountRepositoryProvider),
    ref.watch(categoryRepositoryProvider),
  );
});

final universalTransferServiceProvider = Provider<UniversalTransferService>((ref) {
  return UniversalTransferService(
    ref.watch(transactionRepositoryProvider),
    ref.watch(investmentTransferServiceProvider),
    ref.watch(investmentAccountRepositoryProvider),
  );
});

final dividendMaturityCheckerProvider = Provider<DividendMaturityChecker>((ref) {
  return DividendMaturityChecker(
    ref.watch(databaseProvider),
    ref.watch(holdingRepositoryProvider),
  );
});

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  return BackupRepository(ref.watch(databaseProvider));
});
