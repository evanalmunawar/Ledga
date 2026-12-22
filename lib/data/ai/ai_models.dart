import 'dart:typed_data';

import '../../core/l10n/l10n.dart';

/// Format permintaan yang dipakai sebuah penyedia AI.
enum AiApiKind {
  /// Format "chat completions" ala OpenAI. Dipakai juga oleh Gemini,
  /// DeepSeek, OpenRouter, Groq, Ollama, dan banyak penyedia lain.
  openaiCompatible,

  /// Format Messages milik Anthropic (Claude).
  anthropic,
}

/// Pengaturan awal sebuah penyedia. Nama model dan alamat tetap bisa diubah
/// pengguna karena penyedia sering mengganti nama model.
class AiProviderPreset {
  final String id;
  final String name;
  final AiApiKind kind;
  final String baseUrl;
  final String defaultModel;

  /// True bila alamat API diisi pengguna sendiri.
  final bool customUrl;

  /// Alamat halaman pembuatan API key (hanya teks petunjuk, bukan tautan).
  final String keyHelp;

  const AiProviderPreset({
    required this.id,
    required this.name,
    required this.kind,
    required this.baseUrl,
    required this.defaultModel,
    this.customUrl = false,
    this.keyHelp = '',
  });

  String get label => id == 'custom' ? tr('Lainnya', 'Other') : name;
}

const aiProviders = <AiProviderPreset>[
  AiProviderPreset(
    id: 'gemini',
    name: 'Gemini',
    kind: AiApiKind.openaiCompatible,
    baseUrl: 'https://generativelanguage.googleapis.com/v1beta/openai',
    defaultModel: 'gemini-2.5-flash',
    keyHelp: 'aistudio.google.com/apikey',
  ),
  AiProviderPreset(
    id: 'openai',
    name: 'OpenAI',
    kind: AiApiKind.openaiCompatible,
    baseUrl: 'https://api.openai.com/v1',
    defaultModel: 'gpt-4o-mini',
    keyHelp: 'platform.openai.com/api-keys',
  ),
  AiProviderPreset(
    id: 'deepseek',
    name: 'DeepSeek',
    kind: AiApiKind.openaiCompatible,
    baseUrl: 'https://api.deepseek.com/v1',
    defaultModel: 'deepseek-chat',
    keyHelp: 'platform.deepseek.com/api_keys',
  ),
  AiProviderPreset(
    id: 'claude',
    name: 'Claude',
    kind: AiApiKind.anthropic,
    baseUrl: 'https://api.anthropic.com/v1',
    defaultModel: 'claude-haiku-5-5',
    keyHelp: 'console.anthropic.com/settings/keys',
  ),
  AiProviderPreset(
    id: 'openrouter',
    name: 'OpenRouter',
    kind: AiApiKind.openaiCompatible,
    baseUrl: 'https://openrouter.ai/api/v1',
    defaultModel: 'google/gemini-2.5-flash',
    keyHelp: 'openrouter.ai/keys',
  ),
  AiProviderPreset(
    id: 'custom',
    name: 'Custom',
    kind: AiApiKind.openaiCompatible,
    baseUrl: '',
    defaultModel: '',
    customUrl: true,
  ),
];

/// Cari penyedia berdasarkan id; kalau tidak ditemukan pakai yang pertama.
AiProviderPreset aiPresetFor(String id) {
  for (final p in aiProviders) {
    if (p.id == id) return p;
  }
  return aiProviders.first;
}

/// Pengaturan AI yang tersimpan di perangkat. API key sengaja tidak ada di
/// sini: key hanya hidup di penyimpanan aman OS (lihat AiKeyStore).
class AiConfig {
  final String providerId;
  final String model;

  /// Model cadangan, dicoba berurutan bila [model] gagal.
  final List<String> fallbacks;

  /// Daftar model hasil deteksi dari penyedia.
  final List<String> available;

  /// Model pembuat gambar; kosong bila penyedia tidak punya.
  final String imageModel;
  final String baseUrl;
  final bool bubbleVisible;

  /// Boleh membaca data Ledga (saldo, transaksi, dll.) lewat alat baca-saja.
  final bool allowData;

  /// Apakah API key sudah tersimpan.
  final bool hasKey;

  /// False selama pengaturan masih dibaca dari penyimpanan.
  final bool loaded;

  const AiConfig({
    this.providerId = 'gemini',
    this.model = 'gemini-2.5-flash',
    this.fallbacks = const [],
    this.available = const [],
    this.imageModel = '',
    this.baseUrl = '',
    this.bubbleVisible = true,
    this.allowData = true,
    this.hasKey = false,
    this.loaded = false,
  });

  AiProviderPreset get preset => aiPresetFor(providerId);

  /// Alamat dasar yang benar-benar dipakai.
  String get effectiveBaseUrl =>
      preset.customUrl ? baseUrl.trim() : preset.baseUrl;

  AiConfig copyWith({
    String? providerId,
    String? model,
    List<String>? fallbacks,
    List<String>? available,
    String? imageModel,
    String? baseUrl,
    bool? bubbleVisible,
    bool? allowData,
    bool? hasKey,
    bool? loaded,
  }) {
    return AiConfig(
      providerId: providerId ?? this.providerId,
      model: model ?? this.model,
      fallbacks: fallbacks ?? this.fallbacks,
      available: available ?? this.available,
      imageModel: imageModel ?? this.imageModel,
      baseUrl: baseUrl ?? this.baseUrl,
      bubbleVisible: bubbleVisible ?? this.bubbleVisible,
      allowData: allowData ?? this.allowData,
      hasKey: hasKey ?? this.hasKey,
      loaded: loaded ?? this.loaded,
    );
  }
}

enum AiRole { user, assistant }

class AiMessage {
  final AiRole role;
  final String text;

  /// Nama data yang dibaca asisten untuk menjawab (hanya untuk balasan).
  final List<String> tools;

  /// Id draf (transaksi, anggaran, target) yang disiapkan di balasan ini.
  final List<String> proposals;

  /// Teks yang ditampilkan di chat bila berbeda dari [text] (mis. pesan
  /// dengan lampiran besar yang hanya ditampilkan ringkas).
  final String? display;

  /// Pengganti ringkas [text] untuk giliran-giliran berikutnya.
  final String? stub;

  /// Gambar yang dibuat di balasan ini (hanya di memori).
  final List<Uint8List> images;

  const AiMessage(
    this.role,
    this.text, {
    this.tools = const [],
    this.proposals = const [],
    this.display,
    this.stub,
    this.images = const [],
  });
}
