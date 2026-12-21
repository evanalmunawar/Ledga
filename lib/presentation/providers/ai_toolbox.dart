import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/currency_converter.dart';
import '../../data/ai/ai_proposals.dart';
import '../../data/ai/ai_tools.dart';
import 'ai_proposal_store.dart';
import 'data_providers.dart';
import 'exchange_rate_provider.dart';
import 'finance_providers.dart';
import 'repository_providers.dart';

/// Alat baca-saja yang boleh dipakai asisten AI untuk melihat data Ledga.
///
/// Prinsipnya: hanya mengirim yang dibutuhkan untuk menjawab. Nomor rekening,
/// nama pemilik, dan data kartu tidak pernah ikut. Angka memakai provider
/// yang sama dengan layar aplikasi, jadi hasilnya cocok dengan yang terlihat.
/// Alat baca hanya membaca. Alat `propose_*` tidak menulis apa pun: ia hanya
/// membuat draf yang baru tersimpan setelah pengguna menekan Simpan.
class LedgaToolbox implements AiToolbox {
  LedgaToolbox(this._ref);

  final Ref _ref;

  static const _maxJsonChars = 14000;

  static const _periodSchema = {
    'type': 'string',
    'description':
        'Shortcut period: today, yesterday, this_week, last_week, this_month, '
            'last_month, last_30_days, this_year, last_year, or all.',
  };
  static const _startSchema = {
    'type': 'string',
    'description': 'Start date YYYY-MM-DD (inclusive). Overrides period.',
  };
  static const _endSchema = {
    'type': 'string',
    'description': 'End date YYYY-MM-DD (inclusive). Overrides period.',
  };

  static const List<AiToolSpec> _specs = [
    AiToolSpec(
      name: 'get_overview',
      description: 'Current financial overview: total balance across all '
          'wallets (IDR), this month income and expense, and number of wallets.',
      parameters: {'type': 'object', 'properties': <String, Object?>{}},
    ),
    AiToolSpec(
      name: 'list_accounts',
      description: 'List the active wallets/accounts with type, currency and '
          'current balance in their own currency.',
      parameters: {'type': 'object', 'properties': <String, Object?>{}},
    ),
    AiToolSpec(
      name: 'list_categories',
      description: 'List expense and income category names.',
      parameters: {'type': 'object', 'properties': <String, Object?>{}},
    ),
    AiToolSpec(
      name: 'search_transactions',
      description: 'Find individual transactions (newest first by default). '
          'Use filters to narrow down. Returns at most `limit` rows plus the '
          'total number of matches and totals in IDR.',
      parameters: {
        'type': 'object',
        'properties': {
          'period': _periodSchema,
          'start_date': _startSchema,
          'end_date': _endSchema,
          'type': {
            'type': 'string',
            'enum': ['expense', 'income', 'transfer'],
          },
          'category': {
            'type': 'string',
            'description': 'Category name or part of it.',
          },
          'account': {
            'type': 'string',
            'description': 'Wallet name or part of it.',
          },
          'query': {
            'type': 'string',
            'description': 'Text contained in the transaction note.',
          },
          'min_amount': {'type': 'number'},
          'max_amount': {'type': 'number'},
          'sort': {
            'type': 'string',
            'enum': ['newest', 'oldest', 'largest'],
          },
          'limit': {
            'type': 'integer',
            'description': 'Rows to return, default 25, max 100.',
          },
        },
      },
    ),
    AiToolSpec(
      name: 'summarize_transactions',
      description: 'Totals of expenses or income grouped by category, month, '
          'wallet or day, in IDR. Transfers and debt-related transactions are '
          'excluded. Default period is this_month.',
      parameters: {
        'type': 'object',
        'properties': {
          'period': _periodSchema,
          'start_date': _startSchema,
          'end_date': _endSchema,
          'type': {
            'type': 'string',
            'enum': ['expense', 'income'],
            'description': 'Default expense.',
          },
          'group_by': {
            'type': 'string',
            'enum': ['category', 'month', 'account', 'day'],
            'description': 'Default category.',
          },
          'top': {
            'type': 'integer',
            'description': 'Max groups to return, default 15.',
          },
        },
      },
    ),
    AiToolSpec(
      name: 'get_budgets',
      description: 'Budgets for the current month: limit, spent, remaining and '
          'percent used per category (IDR).',
      parameters: {'type': 'object', 'properties': <String, Object?>{}},
    ),
    AiToolSpec(
      name: 'get_goals',
      description: 'Savings goals with target, saved amount, progress and '
          'deadline (IDR).',
      parameters: {'type': 'object', 'properties': <String, Object?>{}},
    ),
    AiToolSpec(
      name: 'get_debts',
      description: 'Debts the user owes and money owed to the user: principal, '
          'paid, remaining and next due date. Unsettled only unless '
          'include_settled is true.',
      parameters: {
        'type': 'object',
        'properties': {
          'include_settled': {'type': 'boolean'},
        },
      },
    ),
    AiToolSpec(
      name: 'propose_transactions',
      description: 'Prepare one or more transactions for the user to review. '
          'NOTHING is saved by this tool: the user sees a card in the chat, '
          'edits it, and presses Save. Use exact wallet and category names '
          'from list_accounts / list_categories. At most 80 rows per call; '
          'call again for more. Amounts are plain positive numbers in the '
          'wallet currency without thousands separators.',
      parameters: {
        'type': 'object',
        'properties': {
          'transactions': {
            'type': 'array',
            'items': {
              'type': 'object',
              'properties': {
                'date': {
                  'type': 'string',
                  'description': 'YYYY-MM-DD',
                },
                'type': {
                  'type': 'string',
                  'enum': ['expense', 'income', 'transfer'],
                },
                'amount': {'type': 'number'},
                'account': {
                  'type': 'string',
                  'description': 'Wallet name (source wallet for transfers).',
                },
                'to_account': {
                  'type': 'string',
                  'description': 'Destination wallet, transfers only.',
                },
                'category': {
                  'type': 'string',
                  'description': 'Category name, not for transfers.',
                },
                'note': {'type': 'string'},
              },
              'required': ['date', 'type', 'amount'],
            },
          },
        },
        'required': ['transactions'],
      },
    ),
    AiToolSpec(
      name: 'propose_budget',
      description: 'Prepare a monthly budget limit for an expense category. '
          'Nothing is saved until the user confirms the card in the chat.',
      parameters: {
        'type': 'object',
        'properties': {
          'category': {'type': 'string', 'description': 'Expense category name.'},
          'amount': {'type': 'number', 'description': 'Monthly limit in IDR.'},
        },
        'required': ['category', 'amount'],
      },
    ),
    AiToolSpec(
      name: 'propose_goal',
      description: 'Prepare a new savings goal. Nothing is saved until the '
          'user confirms the card in the chat.',
      parameters: {
        'type': 'object',
        'properties': {
          'name': {'type': 'string'},
          'target_amount': {'type': 'number', 'description': 'Target in IDR.'},
          'deadline': {'type': 'string', 'description': 'YYYY-MM-DD, optional.'},
          'note': {'type': 'string'},
        },
        'required': ['name', 'target_amount'],
      },
    ),
  ];

  @override
  List<AiToolSpec> get specs => _specs;

  @override
  Future<String> call(String name, Map<String, dynamic> args) async {
    try {
      await _ready();
      final Object out;
      switch (name) {
        case 'get_overview':
          out = _overview();
        case 'list_accounts':
          out = _accounts();
        case 'list_categories':
          out = await _categories();
        case 'search_transactions':
          out = await _search(args);
        case 'summarize_transactions':
          out = await _summarize(args);
        case 'get_budgets':
          out = await _budgets();
        case 'get_goals':
          out = _goals();
        case 'get_debts':
          out = _debts(args['include_settled'] == true);
        case 'propose_transactions':
          out = await _proposeTransactions(args);
        case 'propose_budget':
          out = await _proposeBudget(args);
        case 'propose_goal':
          out = await _proposeGoal(args);
        default:
          out = {'error': 'Unknown tool: $name'};
      }
      final text = jsonEncode(out);
      if (text.length > _maxJsonChars) {
        return jsonEncode({
          'error': 'Result too large. Narrow the period or add filters, '
              'or lower limit.',
        });
      }
      return text;
    } on FormatException catch (e) {
      return jsonEncode({'error': e.message});
    } catch (_) {
      return jsonEncode({'error': 'Could not read the data.'});
    }
  }

  /// Pastikan semua aliran data sudah punya nilai sebelum membaca turunannya.
  Future<void> _ready() async {
    await _ref.read(accountsStreamProvider.future);
    await _ref.read(transactionsStreamProvider.future);
    await _ref.read(budgetsStreamProvider.future);
    await _ref.read(goalsStreamProvider.future);
    await _ref.read(allGoalContributionsProvider.future);
    await _ref.read(debtsStreamProvider.future);
    await _ref.read(allDebtPaymentsProvider.future);
  }

  // ---- Bantuan ----

  double _idr(double amount, String currency) => convertToIdr(
        amount: amount,
        currencyCode: currency,
        usdToIdrRate: _ref.read(exchangeRateProvider).rate,
      );

  double _round(double v) => (v * 100).roundToDouble() / 100;

  String _date(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  String? _s(Map<String, dynamic> a, String k) {
    final v = a[k];
    if (v == null) return null;
    final t = '$v'.trim();
    return t.isEmpty ? null : t;
  }

  double? _n(Map<String, dynamic> a, String k) {
    final v = a[k];
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v.trim());
    return null;
  }

  int _limit(Map<String, dynamic> a, String k, int def, int max) {
    final v = _n(a, k)?.toInt() ?? def;
    return v < 1 ? def : (v > max ? max : v);
  }

  List<Account> get _allAccounts =>
      _ref.read(accountsStreamProvider).value ?? const <Account>[];

  List<LedgerEntry> get _allTransactions =>
      _ref.read(transactionsStreamProvider).value ?? const <LedgerEntry>[];

  Future<Map<String, String>> _categoryNames() async {
    final repo = _ref.read(categoryRepositoryProvider);
    final map = <String, String>{};
    for (final type in const ['expense', 'income']) {
      for (final c in await repo.getCategoriesByType(type)) {
        map[c.id] = c.name;
      }
    }
    return map;
  }

  // ---- Alat ----

  Map<String, Object?> _overview() {
    final accounts = _allAccounts
        .where((a) => !a.isArchived && !a.usesPockets)
        .toList();
    final income = _ref.read(monthlyIncomeProvider);
    final expense = _ref.read(monthlyExpenseProvider);
    final now = DateTime.now();
    return {
      'today': _date(now),
      'month': '${now.year}-${now.month.toString().padLeft(2, '0')}',
      'total_balance_idr': _round(_ref.read(totalBalanceProvider)),
      'total_balance_needs_exchange_rate':
          _ref.read(totalBalanceNeedsExchangeRateProvider),
      'income_this_month_idr': _round(income),
      'expense_this_month_idr': _round(expense),
      'net_this_month_idr': _round(income - expense),
      'wallet_count': accounts.length,
    };
  }

  Map<String, Object?> _accounts() {
    final balances = _ref.read(accountBalancesProvider);
    final byId = {for (final a in _allAccounts) a.id: a};
    final rows = <Map<String, Object?>>[];
    for (final a in _allAccounts) {
      if (a.isArchived || a.usesPockets) continue;
      final parent = a.parentAccountId == null ? null : byId[a.parentAccountId];
      rows.add({
        'name': a.name,
        'type': a.type,
        'currency': a.currency,
        'balance': _round(balances[a.id] ?? 0),
        if (parent != null) 'pocket_of': parent.name,
      });
    }
    return {'accounts': rows};
  }

  Future<Map<String, Object?>> _categories() async {
    final repo = _ref.read(categoryRepositoryProvider);
    return {
      'expense': [
        for (final c in await repo.getCategoriesByType('expense')) c.name,
      ],
      'income': [
        for (final c in await repo.getCategoriesByType('income')) c.name,
      ],
    };
  }

  Future<Map<String, Object?>> _search(Map<String, dynamic> a) async {
    final range = resolveAiRange(
      period: _s(a, 'period'),
      startDate: _s(a, 'start_date'),
      endDate: _s(a, 'end_date'),
    );
    final type = _s(a, 'type');
    final category = _s(a, 'category')?.toLowerCase();
    final account = _s(a, 'account')?.toLowerCase();
    final query = _s(a, 'query')?.toLowerCase();
    final minAmount = _n(a, 'min_amount');
    final maxAmount = _n(a, 'max_amount');
    final sort = _s(a, 'sort') ?? 'newest';
    final limit = _limit(a, 'limit', 25, 100);

    final names = await _categoryNames();
    final accounts = {for (final x in _allAccounts) x.id: x};

    final found = <LedgerEntry>[];
    for (final tx in _allTransactions) {
      if (range != null && !range.contains(tx.date)) continue;
      if (type != null && tx.type != type) continue;
      if (minAmount != null && tx.amount < minAmount) continue;
      if (maxAmount != null && tx.amount > maxAmount) continue;
      if (category != null) {
        final n = (names[tx.categoryId] ?? '').toLowerCase();
        if (!n.contains(category)) continue;
      }
      if (account != null) {
        final from = (accounts[tx.accountId]?.name ?? '').toLowerCase();
        final to = (accounts[tx.toAccountId]?.name ?? '').toLowerCase();
        if (!from.contains(account) && !to.contains(account)) continue;
      }
      if (query != null && !tx.note.toLowerCase().contains(query)) continue;
      found.add(tx);
    }

    if (sort == 'oldest') {
      found.sort((x, y) => x.date.compareTo(y.date));
    } else if (sort == 'largest') {
      found.sort((x, y) => y.amount.compareTo(x.amount));
    } else {
      found.sort((x, y) => y.date.compareTo(x.date));
    }

    var income = 0.0;
    var expense = 0.0;
    for (final tx in found) {
      final cur = accounts[tx.accountId]?.currency ?? 'IDR';
      if (tx.type == 'income') income += _idr(tx.amount, cur);
      if (tx.type == 'expense') expense += _idr(tx.amount, cur);
    }

    return {
      if (range != null) 'from': range.startIso,
      if (range != null) 'to': range.endIso,
      'total_matches': found.length,
      'shown': found.length > limit ? limit : found.length,
      'income_total_idr': _round(income),
      'expense_total_idr': _round(expense),
      'transactions': [
        for (final tx in found.take(limit))
          {
            'date': _date(tx.date),
            'type': tx.type,
            'amount': _round(tx.amount),
            'currency': accounts[tx.accountId]?.currency ?? 'IDR',
            'account': accounts[tx.accountId]?.name,
            if (tx.toAccountId != null)
              'to_account': accounts[tx.toAccountId]?.name,
            'category': names[tx.categoryId],
            if (tx.note.trim().isNotEmpty) 'note': _clip(tx.note),
          },
      ],
    };
  }

  String _clip(String s) {
    final t = s.trim();
    return t.length > 80 ? '${t.substring(0, 80)}…' : t;
  }

  Future<Map<String, Object?>> _summarize(Map<String, dynamic> a) async {
    final range = resolveAiRange(
      period: _s(a, 'period'),
      startDate: _s(a, 'start_date'),
      endDate: _s(a, 'end_date'),
      fallback: 'this_month',
    );
    final type = _s(a, 'type') == 'income' ? 'income' : 'expense';
    final groupBy = _s(a, 'group_by') ?? 'category';
    final top = _limit(a, 'top', 15, 62);

    final names = await _categoryNames();
    final accounts = {for (final x in _allAccounts) x.id: x};
    final debtTx = _ref.read(debtTransactionIdsProvider);

    final totals = <String, double>{};
    final counts = <String, int>{};
    var total = 0.0;
    var count = 0;
    for (final tx in _allTransactions) {
      if (tx.type != type || debtTx.contains(tx.id)) continue;
      if (range != null && !range.contains(tx.date)) continue;
      final amount = _idr(tx.amount, accounts[tx.accountId]?.currency ?? 'IDR');
      final String key;
      switch (groupBy) {
        case 'month':
          key = '${tx.date.year}-${tx.date.month.toString().padLeft(2, '0')}';
        case 'day':
          key = _date(tx.date);
        case 'account':
          key = accounts[tx.accountId]?.name ?? '-';
        default:
          key = names[tx.categoryId] ?? 'Uncategorized';
      }
      totals[key] = (totals[key] ?? 0) + amount;
      counts[key] = (counts[key] ?? 0) + 1;
      total += amount;
      count++;
    }

    final keys = totals.keys.toList();
    if (groupBy == 'month' || groupBy == 'day') {
      keys.sort();
    } else {
      keys.sort((x, y) => totals[y]!.compareTo(totals[x]!));
    }
    return {
      if (range != null) 'from': range.startIso,
      if (range != null) 'to': range.endIso,
      'type': type,
      'group_by': groupBy,
      'total_idr': _round(total),
      'transaction_count': count,
      'groups': [
        for (final k in keys.take(top))
          {
            'name': k,
            'total_idr': _round(totals[k]!),
            'count': counts[k],
            if (total > 0) 'share_percent': _round(totals[k]! / total * 100),
          },
      ],
      if (keys.length > top) 'more_groups_not_shown': keys.length - top,
    };
  }

  Future<Map<String, Object?>> _budgets() async {
    final now = DateTime.now();
    final budgets = _ref.read(budgetsStreamProvider).value ?? const <Budget>[];
    final spent = _ref.read(expenseByCategoryProvider(DateTime(now.year, now.month)));
    final names = await _categoryNames();
    final rows = <Map<String, Object?>>[];
    var limitSum = 0.0;
    var spentSum = 0.0;
    for (final b in budgets) {
      final used = spent[b.categoryId] ?? 0;
      limitSum += b.amount;
      spentSum += used;
      rows.add({
        'category': names[b.categoryId] ?? '-',
        'limit_idr': _round(b.amount),
        'spent_idr': _round(used),
        'remaining_idr': _round(b.amount - used),
        'percent_used': b.amount > 0 ? _round(used / b.amount * 100) : 0,
      });
    }
    return {
      'month': '${now.year}-${now.month.toString().padLeft(2, '0')}',
      'budgets': rows,
      'total_limit_idr': _round(limitSum),
      'total_spent_idr': _round(spentSum),
    };
  }

  Map<String, Object?> _goals() {
    final goals = _ref.read(goalsStreamProvider).value ?? const <SavingsGoal>[];
    final saved = _ref.read(goalSavedProvider);
    final today = DateTime.now();
    return {
      'goals': [
        for (final g in goals)
          {
            'name': g.name,
            'target_idr': _round(g.targetAmount),
            'saved_idr': _round(saved[g.id] ?? 0),
            'percent': g.targetAmount > 0
                ? _round((saved[g.id] ?? 0) / g.targetAmount * 100)
                : 0,
            if (g.deadline != null) 'deadline': _date(g.deadline!),
            if (g.deadline != null)
              'days_left': g.deadline!.difference(today).inDays,
          },
      ],
    };
  }

  Map<String, Object?> _debts(bool includeSettled) {
    final debts = _ref.read(debtsStreamProvider).value ?? const <Debt>[];
    final payments =
        _ref.read(allDebtPaymentsProvider).value ?? const <DebtPayment>[];
    final paidBy = <String, double>{};
    for (final p in payments) {
      paidBy[p.debtId] = (paidBy[p.debtId] ?? 0) + p.amount;
    }
    final rows = <Map<String, Object?>>[];
    for (final d in debts) {
      final s = summaryForDebt(d, paidBy[d.id] ?? 0);
      if (s.isSettled && !includeSettled) continue;
      final next = d.kind == 'formal' ? s.nextDueDate(d.startDate) : d.dueDate;
      rows.add({
        'name': d.name,
        'direction': d.direction == 'owed_by_me' ? 'i_owe' : 'owed_to_me',
        'kind': d.kind,
        'principal': _round(d.principal),
        'total_payable': _round(s.totalPayable),
        'paid': _round(s.paid),
        'remaining': _round(s.remaining),
        'settled': s.isSettled,
        if (next != null) 'next_due_date': _date(next),
      });
    }
    return {'debts': rows};
  }

  // ---- Draf (tidak menulis ke database) ----

  static const _pendingNote = 'Nothing is saved yet. Tell the user a card is '
      'waiting in the chat for them to review and press Save. Never say it '
      'is already saved.';

  Future<Map<String, Object?>> _proposeTransactions(
      Map<String, dynamic> a) async {
    final raw = a['transactions'];
    if (raw is! List || raw.isEmpty) {
      return {'error': 'transactions must be a non-empty array.'};
    }
    if (raw.length > 80) {
      return {
        'error': 'Too many rows (${raw.length}). Send at most 80 per call and '
            'call again for the rest.',
      };
    }
    final wallets = _allAccounts
        .where((x) => !x.isArchived && !x.usesPockets)
        .toList();
    final walletRefs = [for (final w in wallets) AiRef(w.id, w.name)];
    final expenseRefs = await _categoryRefs('expense');
    final incomeRefs = await _categoryRefs('income');

    final existing = <String>{
      for (final tx in _allTransactions)
        aiDuplicateKey(tx.date, tx.type, tx.amount, tx.accountId),
    };

    final store = _ref.read(aiProposalStoreProvider.notifier);
    final proposalId = store.newId();
    final drafts = <AiTxDraft>[];
    final skipped = <Map<String, Object?>>[];
    var duplicates = 0;
    var needInput = 0;

    for (var i = 0; i < raw.length; i++) {
      final row = raw[i];
      if (row is! Map) {
        skipped.add({'row': i + 1, 'reason': 'not an object'});
        continue;
      }
      final type = '${row['type']}'.trim().toLowerCase();
      if (type != 'expense' && type != 'income' && type != 'transfer') {
        skipped.add({'row': i + 1, 'reason': 'type must be expense, income or transfer'});
        continue;
      }
      final date = parseAiDate(row['date']);
      if (date == null) {
        skipped.add({'row': i + 1, 'reason': 'date must be a valid YYYY-MM-DD'});
        continue;
      }
      final amount = parseAiAmount(row['amount']);
      if (amount == null || amount <= 0) {
        skipped.add({'row': i + 1, 'reason': 'amount must be a positive number'});
        continue;
      }

      String? accountId;
      final accQuery = '${row['account'] ?? ''}'.trim();
      if (accQuery.isEmpty && walletRefs.length == 1) {
        accountId = walletRefs.first.id;
      } else {
        accountId = aiMatchByName(walletRefs, accQuery).item?.id;
      }
      String? toAccountId;
      String? categoryId;
      if (type == 'transfer') {
        toAccountId = aiMatchByName(walletRefs, '${row['to_account'] ?? ''}').item?.id;
      } else {
        final refs = type == 'income' ? incomeRefs : expenseRefs;
        categoryId = aiMatchByName(refs, '${row['category'] ?? ''}').item?.id;
      }

      final draft = AiTxDraft(
        key: '$proposalId-$i',
        date: date,
        type: type,
        amount: amount,
        accountId: accountId,
        toAccountId: toAccountId,
        categoryId: categoryId,
        note: _clip('${row['note'] ?? ''}'),
      );
      final dup = accountId != null &&
          existing.contains(aiDuplicateKey(date, type, amount, accountId));
      if (dup) duplicates++;
      if (!draft.valid) needInput++;
      drafts.add(draft.copyWith(duplicate: dup, include: !dup));
    }

    if (drafts.isEmpty) {
      return {'error': 'No valid rows.', 'skipped': skipped};
    }
    store.add(AiProposal(
      id: proposalId,
      kind: AiProposalKind.transactions,
      drafts: drafts,
    ));
    return {
      'status': 'pending_user_confirmation',
      'proposal_id': proposalId,
      'rows_ready': drafts.length,
      'rows_possible_duplicates_unchecked': duplicates,
      'rows_needing_user_input': needInput,
      if (skipped.isNotEmpty) 'rows_skipped': skipped,
      'note': _pendingNote,
    };
  }

  Future<List<AiRef>> _categoryRefs(String type) async {
    final repo = _ref.read(categoryRepositoryProvider);
    return [
      for (final c in await repo.getCategoriesByType(type)) AiRef(c.id, c.name),
    ];
  }

  Future<Map<String, Object?>> _proposeBudget(Map<String, dynamic> a) async {
    final refs = await _categoryRefs('expense');
    final match = aiMatchByName(refs, _s(a, 'category'));
    final category = match.item;
    if (category == null) {
      return {
        'error': match.ambiguous
            ? 'Category name is ambiguous. Use an exact name from list_categories.'
            : 'Unknown expense category. Use an exact name from list_categories.',
      };
    }
    final amount = parseAiAmount(a['amount']);
    if (amount == null || amount <= 0) {
      return {'error': 'amount must be a positive number.'};
    }
    final budgets = _ref.read(budgetsStreamProvider).value ?? const <Budget>[];
    double? previous;
    for (final b in budgets) {
      if (b.categoryId == category.id) previous = b.amount;
    }
    final store = _ref.read(aiProposalStoreProvider.notifier);
    final id = store.newId();
    store.add(AiProposal(
      id: id,
      kind: AiProposalKind.budget,
      categoryId: category.id,
      amount: amount,
      previousAmount: previous,
    ));
    return {
      'status': 'pending_user_confirmation',
      'proposal_id': id,
      'category': category.name,
      'monthly_limit_idr': _round(amount),
      if (previous != null) 'current_limit_idr': _round(previous),
      'note': _pendingNote,
    };
  }

  Future<Map<String, Object?>> _proposeGoal(Map<String, dynamic> a) async {
    final name = _s(a, 'name');
    final target = parseAiAmount(a['target_amount']);
    if (name == null) return {'error': 'name is required.'};
    if (target == null || target <= 0) {
      return {'error': 'target_amount must be a positive number.'};
    }
    final deadlineRaw = _s(a, 'deadline');
    final deadline = parseAiDate(deadlineRaw);
    if (deadlineRaw != null && deadline == null) {
      return {'error': 'deadline must be a valid YYYY-MM-DD.'};
    }
    final goals = _ref.read(goalsStreamProvider).value ?? const <SavingsGoal>[];
    final taken = goals.any((g) => g.name.trim().toLowerCase() == name.toLowerCase());
    if (taken) {
      return {'error': 'A goal with this name already exists. Pick another name.'};
    }
    final store = _ref.read(aiProposalStoreProvider.notifier);
    final id = store.newId();
    store.add(AiProposal(
      id: id,
      kind: AiProposalKind.goal,
      name: name.length > 60 ? name.substring(0, 60) : name,
      amount: target,
      deadline: deadline,
      note: _clip(_s(a, 'note') ?? ''),
    ));
    return {
      'status': 'pending_user_confirmation',
      'proposal_id': id,
      'name': name,
      'target_idr': _round(target),
      if (deadline != null) 'deadline': _date(deadline),
      'note': _pendingNote,
    };
  }
}

final aiToolboxProvider = Provider<AiToolbox>((ref) => LedgaToolbox(ref));
