import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/l10n.dart';
import '../../data/ai/ai_catalog.dart';
import '../../data/ai/ai_image.dart';
import '../../data/ai/ai_key_store.dart';
import '../../data/ai/ai_models.dart';
import '../../data/ai/ai_service.dart';
import '../../data/ai/ai_tools.dart';
import '../../data/ai/statement_text.dart';
import 'ai_proposal_store.dart';
import 'ai_toolbox.dart';

/// Pengaturan asisten AI: penyedia, model, alamat, dan status API key.
/// API key sendiri tidak pernah disimpan di sini, hanya status "sudah ada".
class AiConfigNotifier extends StateNotifier<AiConfig> {
  AiConfigNotifier() : super(const AiConfig()) {
    _load();
  }

  static const _pProvider = 'ai_provider';
  static const _pModel = 'ai_model';
  static const _pBase = 'ai_base_url';
  static const _pBubble = 'ai_bubble_visible';
  static const _pAllowData = 'ai_allow_data';

  static const _pFallbacks = 'ai_fallbacks';
  static const _pAvailable = 'ai_available';

  /// Urutan model pilihan: yang pertama utama, sisanya cadangan.
  Future<void> setChain(List<String> chain) async {
    if (chain.isEmpty) return;
    state = state.copyWith(model: chain.first, fallbacks: chain.sublist(1));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pModel, chain.first);
    await prefs.setStringList(_pFallbacks, chain.sublist(1));
  }

  /// Ambil ulang daftar model. Pilihan yang masih ada dipertahankan; kalau
  /// semua sudah hilang, dipilih otomatis.
  Future<bool> refreshModels() async {
    try {
      final key = await AiKeyStore.read();
      if (key == null || key.isEmpty) return false;
      final models = await fetchAiModels(state, key);
      if (models.chat.isEmpty || !mounted) return false;
      final kept = [state.model, ...state.fallbacks]
          .where(models.chat.contains)
          .toList();
      state = state.copyWith(available: models.chat, imageModel: models.image);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_pAvailable, models.chat);
      await prefs.setString('ai_image_model', models.image);
      await setChain(kept.isEmpty ? models.chat.take(3).toList() : kept);
      return true;
    } catch (_) {
      return false; // Offline atau penyedia tidak punya daftar model.
    }
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    var hasKey = false;
    try {
      hasKey = await AiKeyStore.exists();
    } catch (_) {
      // Penyimpanan aman tidak tersedia (mis. Linux tanpa keyring).
    }
    if (!mounted) return;
    final preset = aiPresetFor(prefs.getString(_pProvider) ?? 'gemini');
    state = AiConfig(
      providerId: preset.id,
      model: prefs.getString(_pModel) ?? preset.defaultModel,
      fallbacks: prefs.getStringList(_pFallbacks) ?? const [],
      available: prefs.getStringList(_pAvailable) ?? const [],
      imageModel: prefs.getString('ai_image_model') ?? '',
      baseUrl: prefs.getString(_pBase) ?? '',
      bubbleVisible: prefs.getBool(_pBubble) ?? true,
      allowData: prefs.getBool(_pAllowData) ?? true,
      hasKey: hasKey,
      loaded: true,
    );
  }

  /// Ganti penyedia; model dan alamat kembali ke bawaan penyedia itu.
  Future<void> setProvider(String id) async {
    final preset = aiPresetFor(id);
    state = state.copyWith(
      providerId: preset.id,
      model: preset.defaultModel,
      baseUrl: '',
      fallbacks: const [],
      available: const [],
      imageModel: '',
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pProvider, preset.id);
    await prefs.setString(_pModel, preset.defaultModel);
    await prefs.remove(_pBase);
    await prefs.remove(_pFallbacks);
    await prefs.remove(_pAvailable);
    await prefs.remove('ai_image_model');
  }

  Future<void> setModel(String model) async {
    state = state.copyWith(model: model);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pModel, model);
  }

  Future<void> setBaseUrl(String url) async {
    state = state.copyWith(baseUrl: url);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pBase, url);
  }

  Future<void> setBubbleVisible(bool visible) async {
    state = state.copyWith(bubbleVisible: visible);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pBubble, visible);
  }

  Future<void> setAllowData(bool allow) async {
    state = state.copyWith(allowData: allow);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pAllowData, allow);
  }

  /// Simpan atau ganti API key. Melempar bila penyimpanan aman gagal.
  Future<void> saveKey(String key) async {
    final found = detectAiProvider(key);
    if (found != null &&
        found != state.providerId &&
        !state.preset.customUrl) {
      await setProvider(found);
    }
    await AiKeyStore.save(key);
    if (mounted) state = state.copyWith(hasKey: true);
    await refreshModels();
  }

  Future<void> deleteKey() async {
    await AiKeyStore.delete();
    if (mounted) state = state.copyWith(hasKey: false);
  }
}

final aiConfigProvider =
    StateNotifierProvider<AiConfigNotifier, AiConfig>((ref) {
  return AiConfigNotifier();
});

class AiChatState {
  final List<AiMessage> messages;
  final bool sending;
  final String? error;

  /// Keterangan singkat saat asisten sedang membaca data, mis. "Membaca anggaran…".
  final String? status;

  const AiChatState({
    this.messages = const [],
    this.sending = false,
    this.error,
    this.status,
  });

  AiChatState copyWith({
    List<AiMessage>? messages,
    bool? sending,
    String? error,
    bool clearError = false,
    String? status,
    bool clearStatus = false,
  }) {
    return AiChatState(
      messages: messages ?? this.messages,
      sending: sending ?? this.sending,
      error: clearError ? null : (error ?? this.error),
      status: clearStatus ? null : (status ?? this.status),
    );
  }
}

/// Percakapan dengan asisten. Hanya hidup di memori: tidak ditulis ke disk
/// dan hilang saat aplikasi ditutup.
class AiChatNotifier extends StateNotifier<AiChatState> {
  AiChatNotifier(this._ref) : super(const AiChatState());

  final Ref _ref;

  /// Naik setiap percakapan dikosongkan, supaya balasan yang datang
  /// terlambat dari percakapan lama dibuang.
  int _generation = 0;

  Future<void> send(String text, {AiAttachment? attachment}) async {
    final t = text.trim();
    if ((t.isEmpty && attachment == null) || state.sending) return;
    final AiMessage message;
    if (attachment == null) {
      message = AiMessage(AiRole.user, t);
    } else {
      final instruction = t.isEmpty ? defaultAttachmentInstruction() : t;
      message = AiMessage(
        AiRole.user,
        composeAttachmentMessage(attachment, instruction),
        display: '${attachment.name}\n$instruction',
        stub: attachmentStub(attachment, instruction),
      );
    }
    state = state.copyWith(
      messages: [...state.messages, message],
      sending: true,
      clearError: true,
    );
    await _request();
  }

  /// Kirim ulang pesan terakhir setelah gagal.
  Future<void> retry() async {
    if (state.sending ||
        state.messages.isEmpty ||
        state.messages.last.role != AiRole.user) {
      return;
    }
    state = state.copyWith(sending: true, clearError: true);
    await _request();
  }

  void clear() {
    _generation++;
    state = const AiChatState();
  }

  Future<void> _request({bool refreshed = false}) async {
    final gen = _generation;
    try {
      final config = _ref.read(aiConfigProvider);
      final key = await AiKeyStore.read();
      if (key == null || key.isEmpty) {
        throw AiException(tr('API key belum diisi.', 'No API key set.'));
      }
      // Kirim maksimal 20 pesan terakhir, dimulai dari pesan pengguna.
      // Lampiran besar hanya dikirim penuh pada pesan pengguna terakhir.
      final all = state.messages;
      var lastUser = -1;
      for (var i = all.length - 1; i >= 0; i--) {
        if (all[i].role == AiRole.user) {
          lastUser = i;
          break;
        }
      }
      var history = <AiMessage>[
        for (var i = 0; i < all.length; i++)
          (all[i].stub != null && i != lastUser)
              ? AiMessage(all[i].role, all[i].stub!)
              : all[i],
      ];
      if (history.length > 20) {
        history = history.sublist(history.length - 20);
      }
      while (history.isNotEmpty && history.first.role == AiRole.assistant) {
        history = history.sublist(1);
      }
      final store = _ref.read(aiProposalStoreProvider.notifier);
      final startSeq = store.seq;
      final used = <String>[];
      final base = config.allowData ? _ref.read(aiToolboxProvider) : null;
      final imageBox = config.imageModel.isEmpty
          ? null
          : AiImageToolbox(base, config, key);
      final reply = await AiService.complete(
        config: config,
        apiKey: key,
        history: history,
        system: AiService.systemPrompt(withData: config.allowData),
        tools: imageBox ?? base,
        onTool: (name) {
          if (!mounted || gen != _generation) return;
          if (name == 'generate_image') {
            state = state.copyWith(
                status: tr('Membuat gambar…', 'Creating image…'));
            return;
          }
          final label = aiToolLabel(name);
          if (!used.contains(label)) used.add(label);
          state = state.copyWith(
            status: tr('Membaca $label…', 'Reading $label…'),
          );
        },
      );
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        messages: [
          ...state.messages,
          AiMessage(
            AiRole.assistant,
            reply,
            tools: used,
            images: imageBox?.images ?? const [],
            proposals: store.idsSince(startSeq),
          ),
        ],
        sending: false,
        clearStatus: true,
      );
    } on AiException catch (e) {
      if (!mounted || gen != _generation) return;
      // Model sudah dihapus penyedia: ambil daftar baru lalu coba sekali lagi.
      if (e.modelGone &&
          !refreshed &&
          await _ref.read(aiConfigProvider.notifier).refreshModels()) {
        return _request(refreshed: true);
      }
      state = state.copyWith(sending: false, error: e.message, clearStatus: true);
    } catch (_) {
      if (!mounted || gen != _generation) return;
      state = state.copyWith(
        sending: false,
        clearStatus: true,
        error: tr('Terjadi kesalahan tak terduga. Coba lagi.',
            'Something unexpected went wrong. Try again.'),
      );
    }
  }
}

final aiChatProvider =
    StateNotifierProvider<AiChatNotifier, AiChatState>((ref) {
  return AiChatNotifier(ref);
});
