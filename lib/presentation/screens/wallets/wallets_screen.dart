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

  Future<void> _confirmAndDelete(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(accountRepositoryProvider);
    final usageCount = await repo.countRelatedTransactions(account.id);

    if (!context.mounted) return;

    final message = usageCount > 0
        ? 'Akun "${account.name}" memiliki $usageCount transaksi. '
            'Semua transaksi tersebut akan ikut terhapus permanen.'
        : 'Hapus akun "${account.name}"? Tindakan ini tidak bisa dibatalkan.';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus akun?'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await repo.deleteAccountPermanently(account.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Diambil dari provider gabungan yang reaktif terhadap transaksi baru,
    // sehingga saldo di kartu ini ikut berubah otomatis tanpa reload.
    final balances = ref.watch(accountBalancesProvider);
    final balance = balances[account.id] ?? account.initialBalance;

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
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
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              CurrencyFormatter.format(balance, currencyCode: account.currency),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') {
                  showAddAccountSheet(context, existing: account);
                } else if (value == 'delete') {
                  _confirmAndDelete(context, ref);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit')),
                const PopupMenuItem(value: 'delete', child: Text('Hapus')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
