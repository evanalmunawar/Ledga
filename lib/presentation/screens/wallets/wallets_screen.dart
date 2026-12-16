import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/account_type_helper.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/interest_math.dart';
import '../../../data/repositories/account_repository.dart';
import '../../providers/data_providers.dart';
import '../../providers/hide_balance_provider.dart';
import '../../providers/repository_providers.dart';
import 'add_account_sheet.dart';
import 'adjust_balance_dialog.dart';

/// Layar daftar dompet/akun (kas, bank, e-wallet) beserta saldonya.
///
/// Dompet biasa ditampilkan sebagai kelompok utama; Kantong (sub-dompet,
/// lihat dokumentasi [Accounts] di skema database) ditampilkan menyatu di
/// bawah dompet induknya masing-masing, bisa dibuka/tutup per dompet.
class WalletsScreen extends ConsumerWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topLevelAsync = ref.watch(topLevelAccountsStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dompet'),
      ),
      body: SafeArea(
        child: topLevelAsync.when(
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
                return _AccountGroup(account: accounts[index]);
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

/// Satu dompet beserta Kantong-kantongnya (jika ada), bisa dibuka/tutup.
class _AccountGroup extends ConsumerStatefulWidget {
  final Account account;

  const _AccountGroup({required this.account});

  @override
  ConsumerState<_AccountGroup> createState() => _AccountGroupState();
}

class _AccountGroupState extends ConsumerState<_AccountGroup> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final pocketsByParent = ref.watch(pocketsByParentProvider);
    final pockets = pocketsByParent[widget.account.id] ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AccountCard(
          account: widget.account,
          pocketCount: pockets.length,
          isExpanded: _expanded,
          onToggleExpand: pockets.isNotEmpty
              ? () => setState(() => _expanded = !_expanded)
              : null,
          // Tombol tambah Kantong hanya relevan untuk dompet yang memang
          // dibuat memakai sistem Kantong -- dompet biasa (usesPockets
          // false) tidak pernah bisa punya Kantong (pilihan ini permanen
          // sejak dompet dibuat, lihat dokumentasi tabel Accounts).
          onAddPocket: widget.account.usesPockets
              ? () => showAddAccountSheet(
                    context,
                    forcedParentAccountId: widget.account.id,
                  )
              : null,
        ),
        if (pockets.isNotEmpty && _expanded)
          Padding(
            padding: const EdgeInsets.only(left: 24, top: 8),
            child: Column(
              children: pockets
                  .map((pocket) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _AccountCard(account: pocket, isPocket: true),
                      ))
                  .toList(),
            ),
          ),
      ],
    );
  }
}

class _AccountCard extends ConsumerWidget {
  final Account account;
  final bool isPocket;
  final int pocketCount;
  final bool isExpanded;
  final VoidCallback? onToggleExpand;
  final VoidCallback? onAddPocket;

  const _AccountCard({
    required this.account,
    this.isPocket = false,
    this.pocketCount = 0,
    this.isExpanded = false,
    this.onToggleExpand,
    this.onAddPocket,
  });

  void _copy(BuildContext context, String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label disalin')),
    );
  }

  Future<void> _confirmAndDelete(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(accountRepositoryProvider);
    final usageCount = await repo.countRelatedTransactions(account.id);
    final pocketCount = isPocket ? 0 : await repo.countPockets(account.id);

    if (!context.mounted) return;

    final parts = <String>[];
    if (usageCount > 0) parts.add('$usageCount transaksi');
    if (pocketCount > 0) parts.add('$pocketCount Kantong di dalamnya');

    final message = parts.isNotEmpty
        ? 'Akun "${account.name}" memiliki ${parts.join(' dan ')}. '
            'Semuanya akan ikut terhapus permanen.'
        : 'Hapus akun "${account.name}"? Tindakan ini tidak bisa dibatalkan.';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isPocket ? 'Hapus Kantong?' : 'Hapus akun?'),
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
      try {
        // deleteAccountPermanently sudah menangani penghapusan seluruh
        // Kantong di dalamnya (jika ada) dalam satu transaksi atomic.
        await repo.deleteAccountPermanently(account.id);
      } on MainPocketCannotBeDeletedException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Diambil dari provider gabungan yang reaktif terhadap transaksi baru,
    // sehingga saldo di kartu ini ikut berubah otomatis tanpa reload.
    final balances = ref.watch(accountBalancesProvider);
    final double balance;
    if (!isPocket && account.usesPockets) {
      // Dompet yang memakai sistem Kantong selalu bersaldo nol secara
      // mandiri -- saldo yang ditampilkan di sini adalah TOTAL dari
      // seluruh Kantong di dalamnya, bukan saldo dompet itu sendiri.
      final pocketsByParent = ref.watch(pocketsByParentProvider);
      final pockets = pocketsByParent[account.id] ?? [];
      balance = pockets.fold<double>(
        0,
        (sum, pocket) => sum + (balances[pocket.id] ?? pocket.initialBalance),
      );
    } else {
      balance = balances[account.id] ?? account.initialBalance;
    }

    final rate = account.interestRate;
    final String? interestText = rate == null
        ? null
        : 'Bunga ${rate == rate.roundToDouble() ? rate.toStringAsFixed(0) : rate}% per tahun'
            ' • ${(interestFrequencyLabels[account.interestFrequency] ?? 'Bulanan').toLowerCase()}';

    final holder = (account.accountHolderName ?? '').isEmpty
        ? null
        : account.accountHolderName;
    final number =
        (account.accountNumber ?? '').isEmpty ? null : account.accountNumber;

    return Card(
      color: isPocket ? Theme.of(context).colorScheme.surfaceContainerHighest : null,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        leading: CircleAvatar(
          radius: isPocket ? 16 : 20,
          backgroundColor: (isPocket ? AppColors.income : AppColors.primary)
              .withOpacity(0.15),
          child: Icon(
            isPocket ? Icons.savings_outlined : AccountTypeHelper.iconFor(account.type),
            color: isPocket ? AppColors.income : AppColors.primary,
            size: isPocket ? 16 : 24,
          ),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                account.name,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: isPocket ? 14 : null,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (!isPocket && pocketCount > 0) ...[
              const SizedBox(width: 6),
              Icon(
                isExpanded ? Icons.expand_less : Icons.expand_more,
                size: 18,
                color: Theme.of(context).colorScheme.outline,
              ),
            ],
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isPocket
                  ? 'Kantong'
                  : (pocketCount > 0
                      ? '${AccountTypeHelper.labelFor(account.type)} • $pocketCount Kantong'
                      : AccountTypeHelper.labelFor(account.type)),
            ),
            if (interestText != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(interestText, style: const TextStyle(fontSize: 12)),
              ),
            if (holder != null || number != null)
              InkWell(
                onTap: () => number != null
                    ? _copy(context, 'Nomor rekening', number)
                    : _copy(context, 'Nama lengkap', holder!),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          [
                            if (holder != null) holder,
                            if (number != null) number,
                          ].join(' • '),
                          style: const TextStyle(fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.copy, size: 14),
                    ],
                  ),
                ),
              ),
          ],
        ),
        onTap: onToggleExpand,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              ref.watch(hideBalanceProvider)
                  ? '••••••'
                  : CurrencyFormatter.format(balance, currencyCode: account.currency),
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: isPocket ? 14 : 16,
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'adjust') {
                  showAdjustBalanceDialog(context, ref, account, balance);
                } else if (value == 'edit') {
                  showAddAccountSheet(context, existing: account);
                } else if (value == 'delete') {
                  _confirmAndDelete(context, ref);
                } else if (value == 'add_pocket') {
                  onAddPocket?.call();
                } else if (value == 'copy_number' && number != null) {
                  _copy(context, 'Nomor rekening', number);
                } else if (value == 'copy_name' && holder != null) {
                  _copy(context, 'Nama lengkap', holder);
                }
              },
              itemBuilder: (context) => [
                if (!isPocket && onAddPocket != null)
                  const PopupMenuItem(value: 'add_pocket', child: Text('Tambah Kantong')),
                if (number != null)
                  const PopupMenuItem(
                      value: 'copy_number', child: Text('Salin nomor rekening')),
                if (holder != null)
                  const PopupMenuItem(
                      value: 'copy_name', child: Text('Salin nama lengkap')),
                if (isPocket || !account.usesPockets)
                  const PopupMenuItem(
                      value: 'adjust', child: Text('Sesuaikan saldo')),
                const PopupMenuItem(value: 'edit', child: Text('Edit')),
                // Kantong Utama tidak boleh dihapus, hanya boleh diganti
                // nama -- opsi Hapus disembunyikan untuknya (lihat
                // dokumentasi Accounts.isMainPocket).
                if (!account.isMainPocket)
                  const PopupMenuItem(value: 'delete', child: Text('Hapus')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
