import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/account_type_helper.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import 'add_account_sheet.dart';

/// Layar daftar dompet/akun (kas, bank, e-wallet) beserta saldonya.
class WalletsScreen extends ConsumerWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountsAsync = ref.watch(accountsStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dompet'),
      ),
      body: SafeArea(
        child: accountsAsync.when(
          data: (accounts) {
            if (accounts.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 48,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Belum ada dompet/akun.\nTambahkan dompet pertamamu.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: accounts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                return _AccountCard(account: accounts[index]);
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, st) => Center(child: Text('Gagal memuat akun: $e')),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showAddAccountSheet(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _AccountCard extends ConsumerWidget {
  final Account account;

  const _AccountCard({required this.account});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<double>(
      future: ref.read(accountRepositoryProvider).getCurrentBalance(account.id),
      builder: (context, snapshot) {
        final balance = snapshot.data ?? account.initialBalance;
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: CircleAvatar(
              backgroundColor: AppColors.primary.withOpacity(0.15),
              child: Icon(
                AccountTypeHelper.iconFor(account.type),
                color: AppColors.primary,
              ),
            ),
            title: Text(
              account.name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(AccountTypeHelper.labelFor(account.type)),
            trailing: Text(
              CurrencyFormatter.format(balance, currencyCode: account.currency),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        );
      },
    );
  }
}
