import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/ledga_icons.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

import '../../../data/ai/ai_models.dart';
import '../../../data/ai/statement_picker.dart';
import '../../../data/ai/statement_text.dart';
import '../../providers/ai_providers.dart';
import '../../providers/app_lock_provider.dart';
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
  AiAttachment? _attachment;
  bool _reading = false;
  String? _attachError;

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
    final attachment = text == null ? _attachment : null;
    if (value.isEmpty && attachment == null) return;
    _input.clear();
    ref.read(aiChatProvider.notifier).send(value, attachment: attachment);
    setState(() {
      if (attachment != null) _attachment = null;
      _attachError = null;
    });
  }

  Future<void> _attach() async {
    if (_reading) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(tr('File mutasi (CSV, TXT, PDF)',
                  'Statement file (CSV, TXT, PDF)')),
              onTap: () => Navigator.of(ctx).pop('file'),
            ),
            if (StatementPicker.imagesSupported) ...[
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(tr('Foto atau screenshot dari galeri',
                    'Photo or screenshot from gallery')),
                onTap: () => Navigator.of(ctx).pop('gallery'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(tr('Ambil foto', 'Take a photo')),
                onTap: () => Navigator.of(ctx).pop('camera'),
              ),
            ],
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    setState(() {
      _reading = true;
      _attachError = null;
    });
    try {
      final lock = ref.read(appLockProvider.notifier);
      final picked = await lock.runWithoutLock(
        () => choice == 'file'
            ? StatementPicker.pickFile()
            : StatementPicker.pickImage(
                choice == 'camera' ? ImageSource.camera : ImageSource.gallery),
      );
      if (!mounted) return;
      if (picked != null) setState(() => _attachment = picked);
    } on AttachmentException catch (e) {
      if (mounted) setState(() => _attachError = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _attachError =
            tr('Gagal membaca lampiran.', 'Could not read the attachment.'));
      }
    } finally {
      if (mounted) setState(() => _reading = false);
    }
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
    final canSend = config.hasKey &&
        !chat.sending &&
        (_input.text.trim().isNotEmpty || _attachment != null);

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
                                    text: m.display ?? m.text,
                                    fromUser: m.role == AiRole.user,
                                    tools: m.tools,
                                  ),
                                  for (final id in m.proposals) AiProposalCard(proposalId: id),
                                  for (final img in m.images)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(16),
                                        child: Image.memory(img),
                                      ),
                                    ),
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
            if (_attachment != null || _reading || _attachError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: _AttachmentBar(
                  attachment: _attachment,
                  reading: _reading,
                  error: _attachError,
                  onRemove: () => setState(() {
                    _attachment = null;
                    _attachError = null;
                  }),
                ),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: config.allowData
                          ? tr('Lampirkan mutasi', 'Attach statement')
                          : tr('Aktifkan akses data di pengaturan AI untuk melampirkan',
                              'Enable data access in AI settings to attach'),
                      onPressed: config.hasKey &&
                              config.allowData &&
                              !chat.sending &&
                              !_reading
                          ? _attach
                          : null,
                      icon: const Icon(Icons.attach_file_rounded),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _input,
                        enabled: config.hasKey,
                        minLines: 1,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: _attachment != null
                              ? tr('Instruksi (opsional)', 'Instruction (optional)')
                              : tr('Tanya atau minta bantuan…',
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

class _AttachmentBar extends StatelessWidget {
  final AiAttachment? attachment;
  final bool reading;
  final String? error;
  final VoidCallback onRemove;

  const _AttachmentBar({
    required this.attachment,
    required this.reading,
    required this.error,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    if (reading) {
      return Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Text(tr('Membaca lampiran…', 'Reading attachment…'),
              style: TextStyle(color: s.onSurfaceVariant, fontSize: 13)),
        ],
      );
    }
    final a = attachment;
    if (a == null) {
      return Row(
        children: [
          Expanded(
            child: Text(error ?? '',
                style: TextStyle(color: s.error, fontSize: 13)),
          ),
          IconButton(
            tooltip: tr('Tutup', 'Dismiss'),
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      );
    }
    final info = [
      if (a.pages > 0) tr('${a.pages} halaman', '${a.pages} pages'),
      tr('${a.text.length} karakter', '${a.text.length} characters'),
      if (a.maskedCount > 0)
        tr('${a.maskedCount} nomor disamarkan', '${a.maskedCount} numbers masked'),
      if (a.truncated) tr('terpotong', 'truncated'),
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(
        color: s.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.description_outlined, size: 20, color: s.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(info,
                    style: TextStyle(fontSize: 11, color: s.onSurfaceVariant)),
              ],
            ),
          ),
          IconButton(
            tooltip: tr('Lepas lampiran', 'Remove attachment'),
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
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
                  'Asisten bisa melihat saldo, transaksi, anggaran, target, dan utangmu, dan menyiapkan draf transaksi, anggaran, atau target. Lampirkan file mutasi (CSV, TXT, PDF) atau foto lewat ikon klip untuk mencatat banyak transaksi sekaligus; teksnya dibaca di perangkat dulu. Kamu yang meninjau dan menekan Simpan; asisten tidak menyimpan atau menghapus apa pun sendiri. Data yang dibaca dikirim ke penyedia AI pilihanmu.',
                  'The assistant can look at your balances, transactions, budgets, goals, and debts, and prepare drafts of transactions, budgets, or goals. Attach a statement file (CSV, TXT, PDF) or a photo with the clip icon to add many transactions at once; the text is read on your device first. You review and press Save; it never saves or deletes anything on its own. Data it reads is sent to your chosen AI provider.')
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
