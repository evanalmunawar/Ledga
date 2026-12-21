import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/ai/ai_proposals.dart';
import '../../providers/ai_proposal_store.dart';
import '../../providers/data_providers.dart';

String _fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String _amountText(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

/// Kartu di dalam chat untuk draf yang disiapkan asisten.
class AiProposalCard extends ConsumerStatefulWidget {
  final String proposalId;

  const AiProposalCard({super.key, required this.proposalId});

  @override
  ConsumerState<AiProposalCard> createState() => _AiProposalCardState();
}

class _AiProposalCardState extends ConsumerState<AiProposalCard> {
  bool _busy = false;
  String? _error;

  Future<void> _undo() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final err =
        await ref.read(aiProposalStoreProvider.notifier).undo(widget.proposalId);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(
        aiProposalStoreProvider.select((m) => m[widget.proposalId]));
    if (p == null) return const SizedBox.shrink();
    final names = ref.watch(aiCategoryNamesProvider);
    final s = Theme.of(context).colorScheme;

    String title;
    String subtitle;
    switch (p.kind) {
      case AiProposalKind.transactions:
        final total = p.drafts.length;
        final incomplete =
            p.drafts.where((d) => d.include && !d.valid).length;
        final dups = p.drafts.where((d) => d.duplicate && !d.include).length;
        title = tr('Draf $total transaksi', 'Draft of $total transactions');
        subtitle = p.status == AiProposalStatus.saved
            ? tr('${p.savedTxIds.length} transaksi tersimpan',
                '${p.savedTxIds.length} transactions saved')
            : [
                tr('${p.saveCount} siap disimpan',
                    '${p.saveCount} ready to save'),
                if (incomplete > 0)
                  tr('$incomplete perlu dilengkapi', '$incomplete need details'),
                if (dups > 0)
                  tr('$dups kemungkinan duplikat',
                      '$dups possible duplicates'),
              ].join(' · ');
      case AiProposalKind.budget:
        title = tr('Anggaran ${names[p.categoryId] ?? '-'}',
            'Budget ${names[p.categoryId] ?? '-'}');
        subtitle = tr('${CurrencyFormatter.format(p.amount ?? 0)} per bulan',
            '${CurrencyFormatter.format(p.amount ?? 0)} per month');
      case AiProposalKind.goal:
        title = tr('Target ${p.name ?? ''}', 'Goal ${p.name ?? ''}');
        subtitle = CurrencyFormatter.format(p.amount ?? 0);
    }

    final String statusText;
    switch (p.status) {
      case AiProposalStatus.pending:
        statusText = '';
      case AiProposalStatus.saved:
        statusText = tr('Tersimpan', 'Saved');
      case AiProposalStatus.undone:
        statusText = tr('Sudah diurungkan', 'Undone');
      case AiProposalStatus.dismissed:
        statusText = tr('Diabaikan', 'Dismissed');
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: s.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: s.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(subtitle,
              style: TextStyle(fontSize: 12, color: s.onSurfaceVariant)),
          const SizedBox(height: 10),
          if (p.status == AiProposalStatus.pending)
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: () => showAiProposalSheet(context, p.id),
                  child: Text(tr('Tinjau dan simpan', 'Review and save')),
                ),
                TextButton(
                  onPressed: () => ref
                      .read(aiProposalStoreProvider.notifier)
                      .dismiss(p.id),
                  child: Text(tr('Abaikan', 'Dismiss')),
                ),
              ],
            )
          else
            Row(
              children: [
                Icon(
                  p.status == AiProposalStatus.saved
                      ? Icons.check_circle_rounded
                      : Icons.remove_circle_outline_rounded,
                  size: 18,
                  color: p.status == AiProposalStatus.saved
                      ? context.ledga.income
                      : s.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(statusText,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                if (p.status == AiProposalStatus.saved)
                  TextButton(
                    onPressed: _busy ? null : _undo,
                    child: Text(tr('Urungkan', 'Undo')),
                  ),
              ],
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_error!, style: TextStyle(color: s.error, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

Future<void> showAiProposalSheet(BuildContext context, String proposalId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 680),
    builder: (_) => _ProposalSheet(proposalId: proposalId),
  );
}

class _ProposalSheet extends ConsumerStatefulWidget {
  final String proposalId;

  const _ProposalSheet({required this.proposalId});

  @override
  ConsumerState<_ProposalSheet> createState() => _ProposalSheetState();
}

class _ProposalSheetState extends ConsumerState<_ProposalSheet> {
  final _amount = TextEditingController();
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = ref.read(aiProposalStoreProvider)[widget.proposalId];
    if (p != null) {
      _amount.text = _amountText(p.amount ?? 0);
      _name.text = p.name ?? '';
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _name.dispose();
    super.dispose();
  }

  AiProposalStore get _store => ref.read(aiProposalStoreProvider.notifier);

  void _updateDraft(AiTxDraft d) {
    final p = ref.read(aiProposalStoreProvider)[widget.proposalId];
    if (p == null) return;
    _store.replace(p.copyWith(
      drafts: [for (final x in p.drafts) x.key == d.key ? d : x],
    ));
  }

  Future<void> _edit(AiTxDraft d) async {
    final updated = await showModalBottomSheet<AiTxDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 680),
      builder: (_) => _EditTxSheet(draft: d),
    );
    if (updated != null) _updateDraft(updated);
  }

  void _toggleAll(AiProposal p, bool include) {
    _store.replace(p.copyWith(drafts: [
      for (final d in p.drafts) d.copyWith(include: include),
    ]));
  }

  Future<void> _save(AiProposal p) async {
    if (_busy) return;
    var current = p;
    if (p.kind != AiProposalKind.transactions) {
      final amount = parseAiAmount(_amount.text);
      if (amount == null || amount <= 0) {
        setState(() => _error =
            tr('Nominal harus lebih dari nol.', 'The amount must be above zero.'));
        return;
      }
      if (p.kind == AiProposalKind.goal && _name.text.trim().isEmpty) {
        setState(() => _error = tr('Nama tidak boleh kosong.', 'Name is required.'));
        return;
      }
      current = p.copyWith(
        amount: amount,
        name: p.kind == AiProposalKind.goal ? _name.text.trim() : null,
      );
      _store.replace(current);
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await _store.save(p.id);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _busy = false;
        _error = err;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(
        aiProposalStoreProvider.select((m) => m[widget.proposalId]));
    final s = Theme.of(context).colorScheme;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (p == null) return const SizedBox.shrink();
    final names = ref.watch(aiCategoryNamesProvider);
    final accounts = {
      for (final a in ref.watch(accountsStreamProvider).value ?? const <Account>[])
        a.id: a,
    };
    final pending = p.status == AiProposalStatus.pending;

    final String title;
    switch (p.kind) {
      case AiProposalKind.transactions:
        title = tr('Tinjau transaksi', 'Review transactions');
      case AiProposalKind.budget:
        title = tr('Tinjau anggaran', 'Review budget');
      case AiProposalKind.goal:
        title = tr('Tinjau target tabungan', 'Review savings goal');
    }
    final canSave = pending &&
        !_busy &&
        (p.kind != AiProposalKind.transactions || p.saveCount > 0);
    final saveLabel = p.kind == AiProposalKind.transactions
        ? tr('Simpan ${p.saveCount} transaksi', 'Save ${p.saveCount} transactions')
        : tr('Simpan', 'Save');

    final List<Widget> body;
    if (p.kind == AiProposalKind.transactions) {
      final allOn = p.drafts.every((d) => d.include);
      body = [
        Row(
          children: [
            Expanded(
              child: Text(
                tr('Belum ada yang disimpan. Ketuk baris untuk mengubah.',
                    'Nothing is saved yet. Tap a row to edit it.'),
                style: TextStyle(color: s.onSurfaceVariant, fontSize: 13),
              ),
            ),
            if (pending)
              TextButton(
                onPressed: () => _toggleAll(p, !allOn),
                child: Text(allOn
                    ? tr('Kosongkan', 'Clear all')
                    : tr('Pilih semua', 'Select all')),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (final d in p.drafts)
          _TxRow(
            draft: d,
            enabled: pending,
            currency: accounts[d.accountId]?.currency ?? 'IDR',
            accountName: accounts[d.accountId]?.name,
            toAccountName: accounts[d.toAccountId]?.name,
            categoryName: names[d.categoryId],
            onToggle: (v) => _updateDraft(d.copyWith(include: v)),
            onEdit: () => _edit(d),
          ),
      ];
    } else if (p.kind == AiProposalKind.budget) {
      body = [
        Text(names[p.categoryId] ?? '-',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        const SizedBox(height: 4),
        Text(
          p.previousAmount == null
              ? tr('Belum ada anggaran untuk kategori ini.',
                  'No budget for this category yet.')
              : tr('Saat ini ${CurrencyFormatter.format(p.previousAmount!)} per bulan.',
                  'Currently ${CurrencyFormatter.format(p.previousAmount!)} per month.'),
          style: TextStyle(color: s.onSurfaceVariant, fontSize: 13),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _amount,
          enabled: pending,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
              labelText: tr('Batas per bulan (Rp)', 'Monthly limit (Rp)')),
        ),
      ];
    } else {
      body = [
        TextField(
          controller: _name,
          enabled: pending,
          decoration: InputDecoration(labelText: tr('Nama target', 'Goal name')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amount,
          enabled: pending,
          keyboardType: TextInputType.number,
          decoration:
              InputDecoration(labelText: tr('Jumlah target (Rp)', 'Target (Rp)')),
        ),
        if (p.deadline != null) ...[
          const SizedBox(height: 12),
          Text(
            tr('Tenggat: ${_fmtDate(p.deadline!)}',
                'Deadline: ${_fmtDate(p.deadline!)}'),
            style: TextStyle(color: s.onSurfaceVariant),
          ),
        ],
        if (p.note.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(p.note, style: TextStyle(color: s.onSurfaceVariant, fontSize: 13)),
        ],
      ];
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: keyboardOpen ? 1.0 : 0.92,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: s.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 18)),
                  ),
                  IconButton(
                    tooltip: tr('Tutup', 'Close'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                children: body,
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(_error!, style: TextStyle(color: s.error)),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(pending
                            ? tr('Batal', 'Cancel')
                            : tr('Tutup', 'Close')),
                      ),
                    ),
                    if (pending) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: canSave ? () => _save(p) : null,
                          child: Text(_busy ? tr('Menyimpan…', 'Saving…') : saveLabel),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TxRow extends StatelessWidget {
  final AiTxDraft draft;
  final bool enabled;
  final String currency;
  final String? accountName;
  final String? toAccountName;
  final String? categoryName;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;

  const _TxRow({
    required this.draft,
    required this.enabled,
    required this.currency,
    required this.accountName,
    required this.toAccountName,
    required this.categoryName,
    required this.onToggle,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final l = context.ledga;
    final d = draft;
    final Color amountColor;
    final String sign;
    switch (d.type) {
      case 'income':
        amountColor = l.income;
        sign = '+';
      case 'expense':
        amountColor = l.expense;
        sign = '-';
      default:
        amountColor = s.onSurface;
        sign = '';
    }
    final subtitle = [
      if (d.type == 'transfer')
        '${accountName ?? '?'} → ${toAccountName ?? '?'}'
      else ...[
        categoryName ?? tr('Tanpa kategori', 'No category'),
        accountName ?? tr('Dompet?', 'Wallet?'),
      ],
    ].join(' · ');

    return Opacity(
      opacity: d.include ? 1 : 0.5,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled ? onEdit : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Checkbox(
                value: d.include,
                onChanged: enabled ? (v) => onToggle(v ?? false) : null,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.note.isEmpty ? subtitle : d.note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${_fmtDate(d.date)} · $subtitle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: s.onSurfaceVariant),
                    ),
                    if (d.duplicate || !d.valid)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          !d.valid
                              ? tr('Perlu dilengkapi: ketuk untuk memilih dompet',
                                  'Needs details: tap to pick a wallet')
                              : tr('Kemungkinan sudah tercatat',
                                  'May already be recorded'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: !d.valid ? s.error : l.expense,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$sign${CurrencyFormatter.format(d.amount, currencyCode: currency)}',
                style: TextStyle(fontWeight: FontWeight.w700, color: amountColor),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditTxSheet extends ConsumerStatefulWidget {
  final AiTxDraft draft;

  const _EditTxSheet({required this.draft});

  @override
  ConsumerState<_EditTxSheet> createState() => _EditTxSheetState();
}

class _EditTxSheetState extends ConsumerState<_EditTxSheet> {
  late String _type;
  late DateTime _date;
  String? _accountId;
  String? _toAccountId;
  String? _categoryId;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    _type = d.type;
    _date = d.date;
    _accountId = d.accountId;
    _toAccountId = d.toAccountId;
    _categoryId = d.categoryId;
    _amount.text = _amountText(d.amount);
    _note.text = d.note;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _date = DateTime(picked.year, picked.month, picked.day, 12));
    }
  }

  void _done() {
    final amount = parseAiAmount(_amount.text);
    if (amount == null || amount <= 0) {
      setState(() => _error =
          tr('Nominal harus lebih dari nol.', 'The amount must be above zero.'));
      return;
    }
    if (_accountId == null) {
      setState(() => _error = tr('Pilih dompet.', 'Pick a wallet.'));
      return;
    }
    if (_type == 'transfer' &&
        (_toAccountId == null || _toAccountId == _accountId)) {
      setState(() => _error = tr('Pilih dompet tujuan yang berbeda.',
          'Pick a different destination wallet.'));
      return;
    }
    final base = widget.draft;
    Navigator.of(context).pop(AiTxDraft(
      key: base.key,
      date: _date,
      type: _type,
      amount: amount,
      accountId: _accountId,
      toAccountId: _type == 'transfer' ? _toAccountId : null,
      categoryId: _type == 'transfer' ? null : _categoryId,
      note: _note.text.trim(),
      include: true,
      duplicate: base.duplicate,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final wallets = [
      for (final a in ref.watch(accountsStreamProvider).value ?? const <Account>[])
        if (!a.isArchived && !a.usesPockets) a,
    ];
    final categories = _type == 'income'
        ? ref.watch(incomeCategoriesProvider).value ?? const <Category>[]
        : ref.watch(expenseCategoriesProvider).value ?? const <Category>[];
    final categoryValue =
        categories.any((c) => c.id == _categoryId) ? _categoryId : null;
    final accountValue =
        wallets.any((a) => a.id == _accountId) ? _accountId : null;
    final toValue = wallets.any((a) => a.id == _toAccountId) ? _toAccountId : null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Ubah transaksi', 'Edit transaction'),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'expense', label: Text(tr('Keluar', 'Expense'))),
                ButtonSegment(value: 'income', label: Text(tr('Masuk', 'Income'))),
                ButtonSegment(
                    value: 'transfer', label: Text(tr('Transfer', 'Transfer'))),
              ],
              selected: {_type},
              onSelectionChanged: (v) => setState(() {
                _type = v.first;
                _categoryId = null;
              }),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr('Nominal', 'Amount')),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.event_rounded),
              label: Text(_fmtDate(_date)),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: accountValue,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: _type == 'transfer'
                      ? tr('Dari dompet', 'From wallet')
                      : tr('Dompet', 'Wallet')),
              items: [
                for (final a in wallets)
                  DropdownMenuItem(value: a.id, child: Text(a.name)),
              ],
              onChanged: (v) => setState(() => _accountId = v),
            ),
            const SizedBox(height: 12),
            if (_type == 'transfer')
              DropdownButtonFormField<String>(
                value: toValue,
                isExpanded: true,
                decoration:
                    InputDecoration(labelText: tr('Ke dompet', 'To wallet')),
                items: [
                  for (final a in wallets)
                    DropdownMenuItem(value: a.id, child: Text(a.name)),
                ],
                onChanged: (v) => setState(() => _toAccountId = v),
              )
            else
              DropdownButtonFormField<String>(
                value: categoryValue,
                isExpanded: true,
                decoration:
                    InputDecoration(labelText: tr('Kategori', 'Category')),
                items: [
                  for (final c in categories)
                    DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) => setState(() => _categoryId = v),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: InputDecoration(labelText: tr('Catatan', 'Note')),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: s.error)),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(tr('Batal', 'Cancel')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _done,
                    child: Text(tr('Selesai', 'Done')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
