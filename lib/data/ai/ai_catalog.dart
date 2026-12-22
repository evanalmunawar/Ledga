import 'dart:convert';

import 'package:http/http.dart' as http;

import 'ai_image.dart';
import 'ai_models.dart';

/// Kenali penyedia dari awalan key. Null bila tidak pasti (mis. "sk-" polos
/// dipakai OpenAI dan DeepSeek): key tidak dicoba-coba ke penyedia lain.
String? detectAiProvider(String key) {
  if (key.startsWith('sk-ant-')) return 'claude';
  if (key.startsWith('sk-or-')) return 'openrouter';
  if (key.startsWith('AIza') || key.startsWith('AQ.')) return 'gemini';
  if (key.startsWith('sk-proj-') || key.startsWith('sk-svcacct-')) return 'openai';
  return null;
}

/// Ambil daftar model chat dari penyedia, sudah diurutkan dari yang disarankan.
Future<({List<String> chat, String image})> fetchAiModels(AiConfig config, String key) async {
  final base = config.effectiveBaseUrl.replaceAll(RegExp(r'/+$'), '');
  final claude = config.preset.kind == AiApiKind.anthropic;
  const none = (chat: <String>[], image: '');
  final uri = Uri.parse('$base/models${claude ? '?limit=100' : ''}');
  // Key hanya dikirim lewat https (kecuali server lokal pilihan pengguna).
  if (uri.scheme != 'https' && !config.preset.customUrl) return none;
  final res = await http.get(uri, headers: {
    if (claude) 'x-api-key': key,
    if (claude) 'anthropic-version': '2023-06-01',
    if (!claude) 'Authorization': 'Bearer $key',
  }).timeout(const Duration(seconds: 20));
  if (res.statusCode != 200) return none;
  final data = jsonDecode(utf8.decode(res.bodyBytes));
  final list = data is Map ? data['data'] : null;
  if (list is! List) return none;
  final ids = [
    for (final m in list.whereType<Map>())
      '${m['id']}'.replaceFirst('models/', ''),
  ];
  return (
    chat: rankAiModels(ids, config.providerId),
    image: claude ? '' : pickAiImageModel(ids),
  );
}

/// Buang model non-chat, lalu utamakan yang cepat/hemat, stabil, dan terbaru.
List<String> rankAiModels(List<String> ids, String providerId) {
  final skip = RegExp(r'embed|tts|whisper|audio|realtime|moderation|transcri|'
      r'image|banana|dall-e|imagen|veo|sora|lyria|live|search|computer|robotics|'
      r'guard|babbage|davinci|instruct|aqa|codex|research');
  const tiers = {
    'gemini': [r'flash(?!-lite)', 'flash-lite', 'pro'],
    'openai': [r'gpt.*mini', r'gpt.*nano', r'^gpt'],
    'claude': ['haiku', 'sonnet', 'opus'],
    'deepseek': ['flash', 'chat'],
    'openrouter': [r'google/.*flash', r'openai/.*mini', r'anthropic/.*haiku', 'deepseek/'],
  };
  final prefs = tiers[providerId] ?? const <String>[];
  double score(String id) {
    var tier = prefs.indexWhere((p) => RegExp(p).hasMatch(id));
    if (tier < 0) tier = prefs.length;
    final v = RegExp(r'(\d+)(?:[.-](\d)(?!\d))?').firstMatch(id);
    final version =
        v == null ? 0.0 : double.parse('${v[1]}.${v[2] ?? 0}');
    final unstable = RegExp(r'preview|exp|beta|\d{4}').hasMatch(id) ? 1 : 0;
    return -tier * 10000.0 - unstable * 1000 + version.clamp(0, 99);
  }

  return ids.where((id) => !skip.hasMatch(id)).toList()
    ..sort((a, b) => score(b).compareTo(score(a)));
}
