import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../providers/investment_providers.dart';
import '../../widgets/holding_summary_card.dart';
import '../transactions/transfer_sheet.dart';
import 'add_holding_sheet.dart';
import 'holding_detail_screen.dart';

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
                  color: context.ledga.hero,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(32),
                    topRight: Radius.circular(32),
                    bottomRight: Radius.circular(32),
                    bottomLeft: Radius.circular(12),
                  ),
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
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                        ),
                        onPressed: () => showTransferSheet(context),
                        icon: const Icon(Icons.sync_alt, size: 18),
                        label: const Text('Transfer (Top-up / Tarik / Antar Akun)'),
                      ),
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
                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (holdings.isEmpty)
                        Center(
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
                        )
                      else
                        ...holdings.map((holding) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _HoldingCardWrapper(holding: holding),
                            )),
                      const SizedBox(height: 8),
                      Text('Riwayat Saldo Kas', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      _CashFlowHistory(investmentAccountId: account.id),
                    ],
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

class _CashFlowHistory extends ConsumerWidget {
  final String investmentAccountId;

  const _CashFlowHistory({required this.investmentAccountId});

  String _labelFor(InvestmentCashFlow flow) {
    switch (flow.flowType) {
      case 'transferIn':
        return flow.relatedInvestmentAccountId != null
            ? 'Transfer masuk (antar akun investasi)'
            : 'Top-up dari dompet';
      case 'transferOut':
        return flow.relatedInvestmentAccountId != null
            ? 'Transfer keluar (antar akun investasi)'
            : 'Tarik ke dompet';
      case 'buy':
        return 'Pembelian aset';
      case 'sell':
        return 'Penjualan aset';
      case 'dividend':
        return 'Dividen cair';
      default:
        return flow.flowType;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cashFlowsAsync = ref.watch(cashFlowsForAccountProvider(investmentAccountId));

    return cashFlowsAsync.when(
      data: (flows) {
        if (flows.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Belum ada pergerakan kas.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
            ),
          );
        }

        final isPositive = {'transferIn', 'sell', 'dividend'};

        return Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: flows.map((flow) {
              final positive = isPositive.contains(flow.flowType);
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: (positive ? AppColors.income : AppColors.expense)
                      .withOpacity(0.15),
                  child: Icon(
                    positive ? Icons.add : Icons.remove,
                    color: positive ? AppColors.income : AppColors.expense,
                    size: 18,
                  ),
                ),
                title: Text(_labelFor(flow)),
                subtitle: Text(DateFormat('d MMM yyyy', 'id_ID').format(flow.date)),
                trailing: Text(
                  '${positive ? '+' : '-'}${CurrencyFormatter.format(flow.amount)}',
                  style: TextStyle(
                    color: positive ? AppColors.income : AppColors.expense,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Text('Gagal memuat riwayat: $e'),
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
