import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/account_repository.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/repositories/holding_repository.dart';
import '../../data/repositories/investment_account_repository.dart';
import '../../data/repositories/transaction_repository.dart';
import 'database_provider.dart';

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
