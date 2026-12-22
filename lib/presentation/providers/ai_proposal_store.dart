import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/l10n.dart';
import '../../data/ai/ai_proposals.dart';
import 'data_providers.dart';
import 'finance_providers.dart';
import 'repository_providers.dart';

/// Daftar draf yang disiapkan asisten selama aplikasi berjalan, beserta cara
/// menyimpan dan mengurungkannya. Satu-satunya tempat asisten "menulis" data,
/// dan itu hanya terjadi setelah pengguna menekan Simpan.
class AiProposalStore extends StateNotifier<Map<String, AiProposal>> {
  AiProposalStore(this._ref) : super(const {});

  final Ref _ref;
  static const _uuid = Uuid();
  int _seq = 0;

  /// Nomor urut draf terakhir; dipakai untuk tahu draf mana yang baru dibuat.
  int get seq => _seq;

  String newId() => 'p${++_seq}';

  void add(AiProposal p) => state = {...state, p.id: p};

  void replace(AiProposal p) {
    if (!state.containsKey(p.id)) return;
    state = {...state, p.id: p};
  }

  /// Id draf yang dibuat setelah nomor urut [since].
  List<String> idsSince(int since) {
    final out = <String>[];
    for (final id in state.keys) {
      if ((int.tryParse(id.substring(1)) ?? 0) > since) out.add(id);
    }
    return out;
  }

  void dismiss(String id) {
    final p = state[id];
    if (p == null || p.status != AiProposalStatus.pending) return;
    replace(p.copyWith(status: AiProposalStatus.dismissed));
  }

  void clear() => state = const {};

  /// Simpan draf. Mengembalikan pesan galat, atau null bila berhasil.
  Future<String?> save(String id) async {
    final p = state[id];
    if (p == null || p.status != AiProposalStatus.pending) return null;
    try {
      switch (p.kind) {
        case AiProposalKind.transactions:
          return await _saveTransactions(p);
        case AiProposalKind.budget:
          return await _saveBudget(p);
        case AiProposalKind.goal:
          return await _saveGoal(p);
      }
    } catch (_) {
      return tr('Gagal menyimpan. Tidak ada perubahan yang tersimpan.',
          'Could not save. Nothing was changed.');
    }
  }

  Future<String?> _saveTransactions(AiProposal p) async {
    final repo = _ref.read(transactionRepositoryProvider);
    final done = <String>[];
    try {
      for (final d in p.drafts) {
        if (!d.willSave) continue;
        final txId = _uuid.v4();
        final transfer = d.type == 'transfer';
        await repo.addTransaction(
          id: txId,
          type: d.type,
          amount: d.amount,
          accountId: d.accountId!,
          toAccountId: transfer ? d.toAccountId : null,
          categoryId: transfer ? null : d.categoryId,
          note: d.note,
          date: d.date,
        );
        done.add(txId);
      }
    } catch (_) {
      // Satu gagal, batalkan semua yang sudah masuk supaya tidak setengah jadi.
      for (final t in done) {
        await repo.deleteTransaction(t);
      }
      rethrow;
    }
    if (done.isEmpty) {
      return tr('Tidak ada transaksi lengkap yang bisa disimpan.',
          'No complete transactions to save.');
    }
    replace(p.copyWith(status: AiProposalStatus.saved, savedTxIds: done));
    return null;
  }

  Future<String?> _saveBudget(AiProposal p) async {
    final categoryId = p.categoryId;
    final amount = p.amount;
    if (categoryId == null || amount == null || amount <= 0) {
      return tr('Nominal anggaran tidak valid.', 'The budget amount is invalid.');
    }
    final budgets = _ref.read(budgetsStreamProvider).value ?? const [];
    double? previous;
    for (final b in budgets) {
      if (b.categoryId == categoryId) previous = b.amount;
    }
    await _ref.read(budgetRepositoryProvider).setBudget(categoryId, amount);
    replace(p.copyWith(
      status: AiProposalStatus.saved,
      previousAmount: previous,
      clearPreviousAmount: previous == null,
    ));
    return null;
  }

  Future<String?> _saveGoal(AiProposal p) async {
    final name = p.name?.trim() ?? '';
    final amount = p.amount;
    if (name.isEmpty || amount == null || amount <= 0) {
      return tr('Nama atau target tabungan tidak valid.',
          'The goal name or target is invalid.');
    }
    final goalId = _uuid.v4();
    await _ref.read(goalRepositoryProvider).saveGoal(
          id: goalId,
          name: name,
          targetAmount: amount,
          deadline: p.deadline,
          note: p.note,
        );
    replace(p.copyWith(status: AiProposalStatus.saved, goalId: goalId));
    return null;
  }

  /// Urungkan draf yang sudah disimpan. Mengembalikan pesan galat atau null.
  Future<String?> undo(String id) async {
    final p = state[id];
    if (p == null || p.status != AiProposalStatus.saved) return null;
    try {
      switch (p.kind) {
        case AiProposalKind.transactions:
          final txRepo = _ref.read(transactionRepositoryProvider);
          for (final t in p.savedTxIds) {
            await txRepo.deleteTransaction(t);
          }
        case AiProposalKind.budget:
          final categoryId = p.categoryId;
          if (categoryId != null) {
            final budgetRepo = _ref.read(budgetRepositoryProvider);
            final previous = p.previousAmount;
            if (previous == null) {
              await budgetRepo.clearBudget(categoryId);
            } else {
              await budgetRepo.setBudget(categoryId, previous);
            }
          }
        case AiProposalKind.goal:
          final goalId = p.goalId;
          if (goalId != null) {
            await _ref.read(goalRepositoryProvider).deleteGoal(goalId);
          }
      }
      replace(p.copyWith(status: AiProposalStatus.undone));
      return null;
    } catch (_) {
      return tr('Gagal mengurungkan. Coba lagi.', 'Could not undo. Try again.');
    }
  }
}

final aiProposalStoreProvider =
    StateNotifierProvider<AiProposalStore, Map<String, AiProposal>>((ref) {
  return AiProposalStore(ref);
});

/// Nama kategori (pengeluaran dan pemasukan) berdasarkan id, untuk tampilan.
final aiCategoryNamesProvider = Provider<Map<String, String>>((ref) {
  final map = <String, String>{};
  for (final c in ref.watch(expenseCategoriesProvider).value ?? const []) {
    map[c.id] = c.name;
  }
  for (final c in ref.watch(incomeCategoriesProvider).value ?? const []) {
    map[c.id] = c.name;
  }
  return map;
});
