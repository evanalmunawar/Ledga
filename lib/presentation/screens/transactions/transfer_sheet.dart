import 'package:flutter/material.dart';
import '../../widgets/ledga_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/universal_transfer_service.dart';
import '../../providers/data_providers.dart';
import '../../providers/investment_providers.dart';
import '../../providers/repository_providers.dart';

/// Satu entri yang bisa dipilih sebagai sumber/tujuan transfer di dropdown:
/// dompet biasa, Kantong (ditandai lewat label berindentasi), atau akun
/// investasi.
class _TransferOption {
  final String id;
  final String label;
  final TransferEndpointType type;

  const _TransferOption({required this.id, required this.label, required this.type});
}

/// Menampilkan bottom sheet untuk transfer dana antar dompet, antar Kantong
/// (lintas dompet induk mana pun), antar akun investasi, maupun lintas
/// keduanya -- satu form untuk semua kombinasi lewat [UniversalTransferService].
Future<void> showTransferSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const _TransferSheet(),
  );
}

class _TransferSheet extends ConsumerStatefulWidget {
  const _TransferSheet();

  @override
  ConsumerState<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends ConsumerState<_TransferSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  String? _fromId;
  String? _toId;
  DateTime? _selectedDate;
  bool _isSaving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  List<_TransferOption> _buildOptions(
    List<Account> topLevelAccounts,
    Map<String, List<Account>> pocketsByParent,
    List<InvestmentAccount> investmentAccounts,
  ) {
    final options = <_TransferOption>[];
    for (final account in topLevelAccounts) {
      // Dompet yang memakai sistem Kantong (usesPockets true) tidak
      // pernah ditawarkan sebagai pilihan sendiri -- saldonya selalu nol
      // dan tidak boleh jadi sumber/tujuan transfer langsung, hanya
      // Kantong-kantongnya (termasuk Kantong Utama) yang boleh.
      if (!account.usesPockets) {
        options.add(_TransferOption(
          id: account.id,
          label: account.name,
          type: TransferEndpointType.wallet,
        ));
      }
      final pockets = pocketsByParent[account.id] ?? [];
      for (final pocket in pockets) {
        options.add(_TransferOption(
          id: pocket.id,
          label: account.usesPockets
              ? '${account.name} • ${pocket.name}'
              : '  ↳ ${pocket.name}',
          type: TransferEndpointType.wallet,
        ));
      }
    }
    for (final invAccount in investmentAccounts) {
      options.add(_TransferOption(
        id: invAccount.id,
        label: '${invAccount.name} (Investasi)',
        type: TransferEndpointType.investment,
      ));
    }
    return options;
  }

  Future<void> _save(List<_TransferOption> options) async {
    if (!_formKey.currentState!.validate()) return;

    if (_fromId == null || _toId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih akun asal dan tujuan')),
      );
      return;
    }
    if (_fromId == _toId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Akun asal dan tujuan tidak boleh sama')),
      );
      return;
    }

    setState(() => _isSaving = true);

    final amount = double.tryParse(_amountController.text.replaceAll(',', '.')) ?? 0;
    final fromOption = options.firstWhere((o) => o.id == _fromId);
    final toOption = options.firstWhere((o) => o.id == _toId);

    await ref.read(universalTransferServiceProvider).transfer(
          from: TransferEndpoint(type: fromOption.type, accountId: fromOption.id),
          to: TransferEndpoint(type: toOption.type, accountId: toOption.id),
          amount: amount,
          date: _selectedDate,
          note: _noteController.text.trim(),
        );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final topLevelAsync = ref.watch(topLevelAccountsStreamProvider);
    final pocketsByParent = ref.watch(pocketsByParentProvider);
    final investmentAccountsAsync = ref.watch(investmentAccountsStreamProvider);

    final isLoading = topLevelAsync.isLoading || investmentAccountsAsync.isLoading;
    final options = isLoading
        ? <_TransferOption>[]
        : _buildOptions(
            topLevelAsync.value ?? [],
            pocketsByParent,
            investmentAccountsAsync.value ?? [],
          );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Transfer', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Antar dompet, antar Kantong, antar akun investasi, atau '
                  'campuran keduanya.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
                const SizedBox(height: 20),

                if (isLoading)
                  const Center(child: CircularProgressIndicator())
                else if (options.length < 2)
                  Text(
                    'Butuh minimal 2 akun (dompet/Kantong/investasi) untuk transfer.',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  )
                else ...[
                  LedgaSelect<String>(
                    value: _fromId,
                    decoration: const InputDecoration(
                      labelText: 'Dari',
                      border: OutlineInputBorder(),
                    ),
                    items: options
                        .map((o) => DropdownMenuItem(value: o.id, child: Text(o.label)))
                        .toList(),
                    onChanged: (value) => setState(() => _fromId = value),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Icon(Icons.arrow_downward_rounded,
                        color: Theme.of(context).colorScheme.outline),
                  ),
                  const SizedBox(height: 16),
                  LedgaSelect<String>(
                    value: _toId,
                    decoration: const InputDecoration(
                      labelText: 'Ke',
                      border: OutlineInputBorder(),
                    ),
                    items: options
                        .map((o) => DropdownMenuItem(value: o.id, child: Text(o.label)))
                        .toList(),
                    onChanged: (value) => setState(() => _toId = value),
                  ),
                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: Theme.of(context).textTheme.headlineSmall,
                    decoration: const InputDecoration(
                      labelText: 'Jumlah',
                      prefixText: 'Rp ',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final parsed = double.tryParse((value ?? '').replaceAll(',', '.'));
                      if (parsed == null || parsed <= 0) {
                        return 'Masukkan jumlah yang valid';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.calendar_today_outlined),
                    title: Text(
                      _selectedDate != null
                          ? DateFormat('d MMMM yyyy', 'id_ID').format(_selectedDate!)
                          : 'Hari ini (default)',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _pickDate,
                  ),
                  const SizedBox(height: 8),

                  TextFormField(
                    controller: _noteController,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                      onPressed: _isSaving ? null : () => _save(options),
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Transfer'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
