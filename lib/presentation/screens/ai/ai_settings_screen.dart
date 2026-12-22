import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/ledga_icons.dart';
import '../../../data/ai/ai_key_store.dart';
import '../../../data/ai/ai_models.dart';
import '../../../data/ai/ai_service.dart';
import '../../providers/ai_providers.dart';
import '../../widgets/ledga_controls.dart';
import '../../widgets/ledga_tile.dart';

/// Pengaturan asisten AI: pilih penyedia dan model, simpan API key, atur
/// gelembung. API key hanya bisa disimpan, diganti, dan dihapus; tidak pernah
/// ditampilkan kembali.
class AiSettingsScreen extends ConsumerStatefulWidget {
  const AiSettingsScreen({super.key});

  @override
  ConsumerState<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends ConsumerState<AiSettingsScreen> {
  final _model = TextEditingController();
  final _baseUrl = TextEditingController();
  final _key = TextEditingController();
  bool _replacing = false;
  bool _saving = false;
  bool _testing = false;
  String? _testResult;
  bool _testOk = false;

  @override
  void initState() {
    super.initState();
    final c = ref.read(aiConfigProvider);
    _model.text = c.model;
    _baseUrl.text = c.baseUrl;
  }

  @override
  void dispose() {
    _model.dispose();
    _baseUrl.dispose();
    _key.dispose();
    super.dispose();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _saveKey() async {
    final value = _key.text.trim();
    if (value.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(aiConfigProvider.notifier).saveKey(value);
      _key.clear();
      if (!mounted) return;
      setState(() {
        _replacing = false;
        _testResult = null;
      });
      _snack(tr('API key tersimpan.', 'API key saved.'));
    } catch (_) {
      _snack(tr('Gagal menyimpan key di penyimpanan aman perangkat.',
          'Could not save the key to the device secure storage.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteKey() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Hapus API key?', 'Delete API key?')),
        content: Text(tr(
            'Key dihapus dari perangkat ini. Asisten tidak bisa dipakai sampai kamu memasukkan key lagi.',
            'The key is removed from this device. The assistant stops working until you add a key again.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('Batal', 'Cancel')),
          ),
          FilledButton(
            style: ctx.dangerButtonStyle,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Hapus', 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(aiConfigProvider.notifier).deleteKey();
      if (!mounted) return;
      setState(() {
        _replacing = false;
        _testResult = null;
      });
      _snack(tr('API key dihapus.', 'API key deleted.'));
    } catch (_) {
      _snack(tr('Gagal menghapus key.', 'Could not delete the key.'));
    }
  }

  Future<void> _test() async {
    if (_testing) return;
    setState(() {
      _testing = true;
      _testResult = null;
    });
    String result;
    var ok = false;
    try {
      final key = await AiKeyStore.read();
      if (key == null || key.isEmpty) {
        throw AiException(tr('API key belum diisi.', 'No API key set.'));
      }
      await AiService.complete(
        config: ref.read(aiConfigProvider),
        apiKey: key,
        history: [
          AiMessage(AiRole.user, tr('Balas dengan satu kata: OK', 'Reply with one word: OK')),
        ],
      );
      ok = true;
      result = tr('Terhubung. Key dan model berfungsi.',
          'Connected. The key and model work.');
    } on AiException catch (e) {
      result = e.message;
    } catch (_) {
      result = tr('Gagal menguji koneksi.', 'Connection test failed.');
    }
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testOk = ok;
      _testResult = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(aiConfigProvider);
    final notifier = ref.read(aiConfigProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final l = context.ledga;
    final preset = config.preset;
    final showKeyField = !config.hasKey || _replacing;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: [
            Row(
              children: [
                HoverSurface(
                  radius: 16,
                  color: scheme.surfaceContainer,
                  onTap: () => Navigator.of(context).maybePop(),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Icon(Icons.arrow_back_rounded,
                          color: scheme.onSurface),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    tr('Asisten AI', 'AI assistant'),
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              tr(
                  'Pakai API key milikmu sendiri. Permintaan dikirim langsung dari perangkat ke penyedia yang kamu pilih; Ledga tidak punya server perantara.',
                  'Use your own API key. Requests go straight from this device to the provider you pick; Ledga has no middle server.'),
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 20),
            _Label(tr('Penyedia', 'Provider')),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in aiProviders)
                  ChoiceChip(
                    label: Text(p.label),
                    selected: p.id == config.providerId,
                    onSelected: (_) async {
                      await notifier.setProvider(p.id);
                      final c = ref.read(aiConfigProvider);
                      _model.text = c.model;
                      _baseUrl.text = c.baseUrl;
                      if (mounted) setState(() => _testResult = null);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (config.available.isEmpty)
              TextField(
                controller: _model,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: (v) => notifier.setModel(v.trim()),
                decoration: const InputDecoration(labelText: 'Model'),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in <String>{
                    config.model,
                    ...config.fallbacks,
                    ...config.available.take(12),
                  })
                    Builder(builder: (context) {
                      final chain = [config.model, ...config.fallbacks];
                      final i = chain.indexOf(m);
                      return FilterChip(
                        label: Text(i < 0 ? m : '${i + 1}. $m'),
                        selected: i >= 0,
                        onSelected: (on) => notifier.setChain(on
                            ? [...chain, m]
                            : chain.where((x) => x != m).toList()),
                      );
                    }),
                ],
              ),
            if (config.hasKey)
              TextButton.icon(
                onPressed: () async {
                  final ok = await notifier.refreshModels();
                  _snack(ok
                      ? tr('Daftar model diperbarui.', 'Model list updated.')
                      : tr('Daftar model tidak bisa diambil.',
                          'Could not fetch the model list.'));
                },
                icon: const Icon(Icons.refresh_rounded),
                label: Text(tr('Deteksi model', 'Detect models')),
              ),
            if (preset.customUrl) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _baseUrl,
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: (v) => notifier.setBaseUrl(v.trim()),
                decoration: InputDecoration(
                  labelText: tr('Alamat API (kompatibel OpenAI)',
                      'API address (OpenAI-compatible)'),
                  hintText: 'https://api.example.com/v1',
                ),
              ),
            ],
            Text(
              tr('Nomor 1 model utama, sisanya cadangan sesuai urutan.',
                  'Number 1 is the main model, the rest are fallbacks in order.'),
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 24),
            const _Label('API key'),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (config.hasKey && !_replacing) ...[
                    Row(
                      children: [
                        LedgaTile(
                          markup: LedgaIcons.lock,
                          colors: TileColors.primary(context),
                          size: 40,
                          radius: 14,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('Key tersimpan', 'Key saved'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '•••• •••• •••• ••••',
                                style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    letterSpacing: 2),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      tr(
                          'Disimpan di penyimpanan aman perangkat dan tidak bisa dilihat lagi. Kamu hanya bisa menggantinya atau menghapusnya.',
                          'Stored in the device secure storage and can no longer be viewed. You can only replace or delete it.'),
                      style: TextStyle(
                          color: scheme.onSurfaceVariant, fontSize: 12),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.tonal(
                          onPressed: () => setState(() => _replacing = true),
                          child: Text(tr('Ganti key', 'Replace key')),
                        ),
                        OutlinedButton(
                          onPressed: _testing ? null : _test,
                          child: Text(_testing
                              ? tr('Menguji…', 'Testing…')
                              : tr('Tes koneksi', 'Test connection')),
                        ),
                        TextButton(
                          onPressed: _deleteKey,
                          style: TextButton.styleFrom(
                              foregroundColor: l.expense),
                          child: Text(tr('Hapus key', 'Delete key')),
                        ),
                      ],
                    ),
                    if (_testResult != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _testResult!,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _testOk ? l.income : l.expense,
                        ),
                      ),
                    ],
                  ],
                  if (showKeyField) ...[
                    TextField(
                      controller: _key,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: config.hasKey
                            ? tr('API key baru', 'New API key')
                            : 'API key',
                      ),
                    ),
                    if (preset.keyHelp.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        tr('Buat key di ${preset.keyHelp}',
                            'Create a key at ${preset.keyHelp}'),
                        style: TextStyle(
                            color: scheme.onSurfaceVariant, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        FilledButton(
                          onPressed: _key.text.trim().isEmpty || _saving
                              ? null
                              : _saveKey,
                          child: Text(tr('Simpan key', 'Save key')),
                        ),
                        if (config.hasKey) ...[
                          const SizedBox(width: 10),
                          TextButton(
                            onPressed: () {
                              _key.clear();
                              setState(() => _replacing = false);
                            },
                            child: Text(tr('Batal', 'Cancel')),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: SwitchListTile(
                value: config.bubbleVisible,
                onChanged: (v) => notifier.setBubbleVisible(v),
                title: Text(
                  tr('Tampilkan gelembung AI', 'Show AI bubble'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(tr(
                    'Gelembung bisa digeser dan menempel ke tepi layar',
                    'The bubble can be dragged and snaps to the screen edge')),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: SwitchListTile(
                value: config.allowData,
                onChanged: (v) => notifier.setAllowData(v),
                title: Text(
                  tr('Izinkan asisten membaca data Ledga',
                      'Let the assistant read Ledga data'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(tr(
                    'Membaca saldo, transaksi, anggaran, target, utang, dan menyiapkan draf yang baru tersimpan setelah kamu menekan Simpan. Nomor rekening dan nama pemilik tidak pernah dikirim. Bagian data yang dibaca ikut terkirim ke penyedia.',
                    'Reads balances, transactions, budgets, goals, debts, and prepares drafts that are only saved after you press Save. Account numbers and holder names are never sent. The parts it reads are sent to the provider.')),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: l.sunSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                tr(
                    'Privasi: saat kamu mengirim pesan, isi pesan dan data Ledga yang dibaca asisten untuk menjawab (bila diizinkan) diproses penyedia yang kamu pilih sesuai kebijakan mereka. Tanpa key, tidak ada data yang keluar dari perangkat. Key dan percakapan tidak ikut ekspor, backup, atau sinkron WiFi; percakapan hanya ada di memori dan hilang saat aplikasi ditutup.',
                    'Privacy: when you send a message, its content and the Ledga data the assistant reads to answer (if allowed) are processed by the provider you chose under their policy. Without a key, no data leaves this device. The key and chats are not part of exports, backups, or WiFi sync; chats live in memory only and vanish when the app closes.'),
                style: TextStyle(fontSize: 12, color: l.onSunSoft, height: 1.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
