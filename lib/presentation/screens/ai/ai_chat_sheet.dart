import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/ledga_icons.dart';
import '../../../data/ai/ai_models.dart';
import '../../providers/ai_providers.dart';
import '../../widgets/ledga_controls.dart';
import '../../widgets/ledga_tile.dart';
import 'ai_proposal_ui.dart';
import 'ai_settings_screen.dart';

/// Buka panel chat asisten sebagai sheet dari bawah.
Future<void> showAiChatSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 680),
    builder: (_) => const AiChatSheet(),
  );
}

class AiChatSheet extends ConsumerStatefulWidget {
  const AiChatSheet({super.key});

  @override
  ConsumerState<AiChatSheet> createState() => _AiChatSheetState();
}

class _AiChatSheetState extends ConsumerState<AiChatSheet> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _send([String? text]) {
    final value = (text ?? _input.text).trim();
    if (value.isEmpty) return;
    _input.clear();
    ref.read(aiChatProvider.notifier).send(value);
    setState(() {});
  }

  void _openSettings() {
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute<void>(builder: (_) => const AiSettingsScreen()));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AiChatState>(aiChatProvider, (prev, next) {
      if (prev == null ||
          prev.messages.length != next.messages.length ||
          prev.sending != next.sending ||
          prev.error != next.error) {
        _scrollToEnd();
      }
    });
    final config = ref.watch(aiConfigProvider);
    final chat = ref.watch(aiChatProvider);
    final scheme = Theme.of(context).colorScheme;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final canSend = config.hasKey && !chat.sending && _input.text.trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: keyboardOpen ? 1.0 : 0.88,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
              child: Row(
                children: [
                  LedgaTile(
                    markup: LedgaIcons.sparkle,
                    colors: TileColors.sun(context),
                    size: 40,
                    radius: 14,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('Asisten Ledga', 'Ledga assistant'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                        Text(
                          '${config.preset.label} · ${config.model}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (chat.messages.isNotEmpty)
                    IconButton(
                      tooltip: tr('Mulai percakapan baru', 'Start a new chat'),
                      onPressed: () =>
                          ref.read(aiChatProvider.notifier).clear(),
                      icon: const Icon(Icons.delete_sweep_outlined),
                    ),
                  IconButton(
                    tooltip: tr('Pengaturan AI', 'AI settings'),
                    onPressed: _openSettings,
                    icon: const Icon(Icons.tune_rounded),
                  ),
                  IconButton(
                    tooltip: tr('Tutup', 'Close'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: scheme.outlineVariant),
            Expanded(
              child: !config.loaded
                  ? const Center(child: CircularProgressIndicator())
                  : !config.hasKey
                      ? _NoKey(onSetup: _openSettings)
                      : chat.messages.isEmpty
                          ? _EmptyChat(
                              withData: config.allowData,
                              onPick: _send,
                            )
                          : ListView(
                              controller: _scroll,
                              padding:
                                  const EdgeInsets.fromLTRB(16, 16, 16, 8),
                              children: [
                                for (final m in chat.messages) ...[
                                  _MessageBubble(
                                    text: m.text,
                                    fromUser: m.role == AiRole.user,
                                    tools: m.tools,
                                  ),
                                  for (final id in m.proposals) AiProposalCard(proposalId: id),
                                ],
                                if (chat.sending) _Typing(status: chat.status),
                                if (chat.error != null)
                                  _ErrorCard(
                                    message: chat.error!,
                                    onRetry: () => ref
                                        .read(aiChatProvider.notifier)
                                        .retry(),
                                  ),
                              ],
                            ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        enabled: config.hasKey,
                        minLines: 1,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: tr('Tanya atau minta bantuan…',
                              'Ask or request help…'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: tr('Kirim', 'Send'),
                      onPressed: canSend ? _send : null,
                      icon: const Icon(Icons.arrow_upward_rounded),
                    ),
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

class _NoKey extends StatelessWidget {
  final VoidCallback onSetup;

  const _NoKey({required this.onSetup});

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LedgaTile(
              markup: LedgaIcons.lock,
              colors: TileColors.sun(context),
              size: 64,
              radius: 22,
            ),
            const SizedBox(height: 16),
            Text(
              tr('Masukkan API key dulu', 'Add an API key first'),
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                  'Asisten memakai API key milikmu sendiri dari penyedia AI pilihanmu (Gemini, OpenAI, Claude, DeepSeek, dll.). Key disimpan aman di perangkat ini.',
                  'The assistant uses your own API key from the AI provider you choose (Gemini, OpenAI, Claude, DeepSeek, etc.). The key is stored securely on this device.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: s.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onSetup,
              child: Text(tr('Atur API key', 'Set up API key')),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  final bool withData;
  final ValueChanged<String> onPick;

  const _EmptyChat({required this.withData, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final ideas = withData
        ? [
            tr('Berapa pengeluaranku bulan ini?',
                'How much did I spend this month?'),
            tr('Kategori apa yang paling boros bulan ini?',
                'Which category costs me the most this month?'),
            tr('Bagaimana kondisi anggaranku?', 'How are my budgets doing?'),
            tr('Catat pengeluaran makan siang Rp35.000 hari ini',
                'Add a lunch expense of Rp35,000 today'),
          ]
        : [
            tr('Jelaskan cara menyusun anggaran 50/30/20',
                'Explain the 50/30/20 budgeting rule'),
            tr('Apa itu dana darurat dan berapa idealnya?',
                'What is an emergency fund and how much is ideal?'),
            tr('Tips menekan pengeluaran bulanan',
                'Tips to cut monthly spending'),
          ];
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          tr('Tanya apa saja soal uangmu', 'Ask anything about your money'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        const SizedBox(height: 8),
        Text(
          withData
              ? tr(
                  'Asisten bisa melihat saldo, transaksi, anggaran, target, dan utangmu, dan menyiapkan draf transaksi, anggaran, atau target. Kamu yang meninjau dan menekan Simpan; asisten tidak menyimpan atau menghapus apa pun sendiri. Data yang dibaca dikirim ke penyedia AI pilihanmu.',
                  'The assistant can look at your balances, transactions, budgets, goals, and debts, and prepare drafts of transactions, budgets, or goals. You review and press Save; it never saves or deletes anything on its own. Data it reads is sent to your chosen AI provider.')
              : tr(
                  'Asisten tidak punya akses ke datamu di Ledga dan hanya menjawab pertanyaan umum soal keuangan.',
                  'The assistant has no access to your data in Ledga and only answers general money questions.'),
          style: TextStyle(color: s.onSurfaceVariant, fontSize: 13),
        ),
        const SizedBox(height: 16),
        for (final idea in ideas)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: LedgaPill(
              markup: LedgaIcons.sparkle,
              label: idea,
              onTap: () => onPick(idea),
            ),
          ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final String text;
  final bool fromUser;
  final List<String> tools;

  const _MessageBubble({
    required this.text,
    required this.fromUser,
    this.tools = const [],
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.85;
    return Align(
      alignment: fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth > 560 ? 560 : maxWidth),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: fromUser ? s.primaryContainer : s.surfaceContainer,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(fromUser ? 20 : 6),
            bottomRight: Radius.circular(fromUser ? 6 : 20),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              text,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: fromUser ? s.onPrimaryContainer : s.onSurface,
              ),
            ),
            if (!fromUser && tools.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                tr('Data dibaca: ${tools.join(', ')}',
                    'Data read: ${tools.join(', ')}'),
                style: TextStyle(fontSize: 11, color: s.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Typing extends StatelessWidget {
  final String? status;

  const _Typing({this.status});

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Text(
            status ?? tr('Menulis jawaban…', 'Writing a reply…'),
            style: TextStyle(color: s.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: l.errorContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: TextStyle(color: l.onErrorContainer, fontSize: 13),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onRetry,
            child: Text(tr('Coba lagi', 'Try again')),
          ),
        ],
      ),
    );
  }
}
