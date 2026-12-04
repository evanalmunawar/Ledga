import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../providers/investment_providers.dart';
import '../../widgets/holding_summary_card.dart';
import 'add_holding_sheet.dart';
import 'holding_detail_screen.dart';
import 'investment_transfer_sheet.dart';

/// Layar detail satu akun investasi: saldo kas, info rekening (dengan
/// tombol salin), dan daftar seluruh holding (saham, emas, obligasi,
/// reksadana) di dalamnya.
class InvestmentAccountDetailScreen extends ConsumerWidget {
  final InvestmentAccount account;

  const InvestmentAccountDetailScreen({super.key, required this.account});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final holdingsAsync = ref.watch(holdingsByAccountProvider(account.id));
    final cashBalance = ref.watch(investmentCashBalanceProvider(account.id));

    return Scaffold(
      appBar: AppBar(
        title: Text(account.name),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primaryLight, AppColors.primary],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Saldo kas (RDN)', style: TextStyle(color: Colors.white70)),
                    const SizedBox(height: 4),
                    Text(
                      CurrencyFormatter.format(cashBalance),
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white70),
                            ),
                            onPressed: () => showInvestmentTransferSheet(
                              context,
                              investmentAccount: account,
                              direction: TransferDirection.toInvestment,
                            ),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Top-up'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white70),
                            ),
                            onPressed: () => showInvestmentTransferSheet(
                              context,
                              investmentAccount: account,
                              direction: TransferDirection.toWallet,
                            ),
                            icon: const Icon(Icons.arrow_outward, size: 18),
                            label: const Text('Tarik'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (account.accountHolderName.isNotEmpty ||
                account.providerName.isNotEmpty ||
                account.rdnBankName.isNotEmpty ||
                account.rdnAccountNumber.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (account.accountHolderName.isNotEmpty)
                          _DetailRow(
                            label: 'Pemilik',
                            value: account.accountHolderName,
                            copyable: true,
                          ),
                        if (account.providerName.isNotEmpty)
                          _DetailRow(label: 'Penyedia', value: account.providerName),
                        if (account.rdnBankName.isNotEmpty)
                          _DetailRow(label: 'Bank RDN', value: account.rdnBankName),
                        if (account.rdnAccountNumber.isNotEmpty)
                          _DetailRow(
                            label: 'No. Rekening',
                            value: account.rdnAccountNumber,
                            copyable: true,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: holdingsAsync.when(
                data: (holdings) {
                  if (holdings.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              size: 48,
                              color: Theme.of(context).colorScheme.outline,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Belum ada aset di akun ini.\nTekan tombol + untuk mencatat pembelian pertama.',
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
                    itemCount: holdings.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final holding = holdings[index];
                      return _HoldingCardWrapper(holding: holding);
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, st) => Center(child: Text('Gagal memuat holding: $e')),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showAddHoldingSheet(context, investmentAccountId: account.id),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _HoldingCardWrapper extends ConsumerWidget {
  final Holding holding;

  const _HoldingCardWrapper({required this.holding});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(holdingSummaryProvider(holding));

    return summaryAsync.when(
      data: (summary) => HoldingSummaryCard(
        summary: summary,
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => HoldingDetailScreen(holding: holding),
            ),
          );
        },
      ),
      loading: () => const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
      error: (e, st) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Gagal memuat ${holding.assetName}: $e'),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool copyable;

  const _DetailRow({required this.label, required this.value, this.copyable = false});

  Future<void> _copyToClipboard(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Disalin ke clipboard'), duration: Duration(seconds: 1)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
          ),
          Expanded(child: Text(value)),
          if (copyable)
            IconButton(
              icon: const Icon(Icons.copy, size: 18),
              visualDensity: VisualDensity.compact,
              onPressed: () => _copyToClipboard(context),
            ),
        ],
      ),
    );
  }
}
