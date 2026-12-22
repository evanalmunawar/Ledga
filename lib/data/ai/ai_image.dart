import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../core/l10n/l10n.dart';
import 'ai_models.dart';
import 'ai_tools.dart';

/// Pilih model gambar: yang cepat/hemat dulu, lalu versi terbaru.
String pickAiImageModel(List<String> ids) {
  double score(String id) {
    final v = RegExp(r'\d+(\.\d)?').firstMatch(id);
    return (RegExp(r'flash|mini|banana').hasMatch(id) ? 1000 : 0) -
        (id.contains('preview') ? 500 : 0) +
        (double.tryParse(v?[0] ?? '') ?? 0).clamp(0, 99);
  }

  final found = ids
      .where((id) => RegExp(r'image|dall-e|banana').hasMatch(id))
      .toList()
    ..sort((a, b) => score(b).compareTo(score(a)));
  return found.isEmpty ? '' : found.first;
}

Future<Uint8List> generateAiImage(
    AiConfig config, String key, String prompt) async {
  final base = config.effectiveBaseUrl.replaceAll(RegExp(r'/+$'), '');
  final model = config.imageModel;
  final gemini = config.providerId == 'gemini';
  final router = config.providerId == 'openrouter';
  final uri = Uri.parse(gemini
      ? '${base.replaceFirst('/openai', '')}/models/$model:generateContent'
      : router
          ? '$base/chat/completions'
          : '$base/images/generations');
  final body = gemini
      ? {
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {
            'responseModalities': ['TEXT', 'IMAGE']
          },
        }
      : router
          ? {
              'model': model,
              'modalities': ['image', 'text'],
              'messages': [
                {'role': 'user', 'content': prompt}
              ],
            }
          : {
              'model': model,
              'prompt': prompt,
              if (model.startsWith('dall-e')) 'response_format': 'b64_json',
            };
  final res = await http
      .post(uri,
          headers: {
            if (gemini) 'x-goog-api-key': key,
            if (!gemini) 'Authorization': 'Bearer $key',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body))
      .timeout(const Duration(seconds: 120));
  if (res.statusCode != 200) {
    throw Exception('HTTP ${res.statusCode}');
  }
  final d = jsonDecode(utf8.decode(res.bodyBytes));
  if (gemini) {
    for (final p in d['candidates'][0]['content']['parts'] as List) {
      final inline = p['inlineData'];
      if (inline != null) return base64Decode(inline['data'] as String);
    }
    throw Exception('no image');
  }
  if (router) {
    final url = d['choices'][0]['message']['images'][0]['image_url']['url'];
    return base64Decode((url as String).split(',').last);
  }
  return base64Decode(d['data'][0]['b64_json'] as String);
}

/// Menambahkan alat pembuat gambar di atas alat data (bila ada).
class AiImageToolbox implements AiToolbox {
  AiImageToolbox(this.inner, this.config, this.apiKey);

  final AiToolbox? inner;
  final AiConfig config;
  final String apiKey;
  final images = <Uint8List>[];

  @override
  List<AiToolSpec> get specs => [
        ...?inner?.specs,
        const AiToolSpec(
          name: 'generate_image',
          description: 'Create an image from a text description. Use only '
              'when the user asks for a picture. Never include personal '
              'financial data unless the user asks for it.',
          parameters: {
            'type': 'object',
            'properties': {
              'prompt': {'type': 'string'}
            },
            'required': ['prompt'],
          },
        ),
      ];

  @override
  Future<String> call(String name, Map<String, dynamic> args) async {
    if (name != 'generate_image') {
      return await inner?.call(name, args) ?? '{"error":"unknown tool"}';
    }
    try {
      images.add(await generateAiImage(config, apiKey, '${args['prompt']}'));
      return '{"ok":true,"note":"The image is already shown in the chat."}';
    } catch (e) {
      return jsonEncode({
        'error': tr('Gagal membuat gambar (model gambar sering butuh akun berbayar).',
            'Image generation failed (image models often need a paid account).'),
        'detail': '$e',
      });
    }
  }
}
