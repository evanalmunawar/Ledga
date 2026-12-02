import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../widgets/balance_summary_card.dart';

/// Layar beranda: menampilkan ringkasan saldo dan transaksi terbaru.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // TODO: Hubungkan dengan data asli dari repository transaksi.
            const BalanceSummaryCard(
              totalBalance: 0,
              totalIncome: 0,
              totalExpense: 0,
            ),
            const SizedBox(height: 24),
            Text(
              'Transaksi terbaru',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            const _EmptyTransactionsPlaceholder(),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // TODO: Buka form tambah transaksi.
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _EmptyTransactionsPlaceholder extends StatelessWidget {
  const _EmptyTransactionsPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 40,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              'Belum ada transaksi.\nTekan tombol + untuk mulai mencatat.',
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
}
