import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/l10n/l10n.dart';
import 'ai_models.dart';

/// Kesalahan yang pesannya aman ditampilkan langsung ke pengguna.
class AiException implements Exception {
  final String message;

  const AiException(this.message);

  @override
  String toString() => message;
}

/// Memanggil penyedia AI pilihan pengguna dengan API key milik pengguna.
/// Tidak ada server perantara: permintaan langsung dari perangkat ke penyedia.
class AiService {
  AiService._();

  static const _timeout = Duration(seconds: 90);

  /// Instruksi dasar untuk asisten. Di tahap ini asisten belum punya akses
  /// ke data aplikasi, jadi ia diminta jujur soal itu.
  static String systemPrompt() => tr(
        'Kamu adalah asisten di dalam Ledga, aplikasi pencatat keuangan pribadi. '
            'Bantu pengguna memahami dan merapikan keuangannya dengan jawaban '
            'singkat, jelas, dan ramah dalam bahasa Indonesia. Saat ini kamu '
            'belum bisa membaca atau mengubah data di aplikasi; kalau diminta, '
            'katakan terus terang dan beri penjelasan atau langkah umum yang '
            'berguna. Jangan mengarang angka milik pengguna.',
        'You are the assistant inside Ledga, a personal finance tracker app. '
            'Help the user understand and organize their money with short, '
            'clear, friendly answers. You cannot read or change data in the '
            'app yet; if asked, say so plainly and give useful general '
            'explanations or steps. Never invent numbers about the user.',
      );

  /// Kirim [history] dan kembalikan balasan teks asisten.
  static Future<String> complete({
    required AiConfig config,
    required String apiKey,
    required List<AiMessage> history,
    String? system,
    http.Client? client,
  }) async {
    final preset = config.preset;
    final base = config.effectiveBaseUrl;
    _checkBase(base);
    final messages = _normalize(history);
    if (messages.isEmpty) {
      throw AiException(tr('Pesan kosong.', 'Empty message.'));
    }
    if (config.model.trim().isEmpty) {
      throw AiException(tr('Nama model belum diisi.', 'Model name is empty.'));
    }
    final trimmed = base.endsWith('/') ? base.substring(0, base.length - 1) : base;

    final http.Response res;
    final String text;
    if (preset.kind == AiApiKind.anthropic) {
      res = await _post(
        Uri.parse('$trimmed/messages'),
        {
          'x-api-key': apiKey,
          'anthropic-version': '2023-06-01',
          'content-type': 'application/json',
        },
        {
          'model': config.model.trim(),
          'max_tokens': 2048,
          if (system != null) 'system': system,
          'messages': messages,
        },
        client,
      );
      _check(res);
      text = _parseAnthropic(res);
    } else {
      res = await _post(
        Uri.parse('$trimmed/chat/completions'),
        {
          'Authorization': 'Bearer $apiKey',
          'Content-Type': 'application/json',
        },
        {
          'model': config.model.trim(),
          'messages': [
            if (system != null) {'role': 'system', 'content': system},
            ...messages,
          ],
        },
        client,
      );
      _check(res);
      text = _parseOpenAi(res);
    }
    if (text.isEmpty) {
      throw AiException(tr('Penyedia mengirim balasan kosong.',
          'The provider returned an empty reply.'));
    }
    return text;
  }

  /// Gabungkan pesan berurutan dari peran yang sama (sebagian penyedia
  /// menolaknya) dan ubah ke bentuk peta untuk JSON.
  static List<Map<String, String>> _normalize(List<AiMessage> history) {
    final out = <Map<String, String>>[];
    for (final m in history) {
      final role = m.role == AiRole.user ? 'user' : 'assistant';
      if (out.isNotEmpty && out.last['role'] == role) {
        out.last['content'] = '${out.last['content']}\n\n${m.text}';
      } else {
        out.add({'role': role, 'content': m.text});
      }
    }
    return out;
  }

  /// Alamat harus https, kecuali ke komputer sendiri atau jaringan lokal
  /// (mis. Ollama). Supaya API key tidak pernah terkirim tanpa enkripsi.
  static void _checkBase(String base) {
    final uri = Uri.tryParse(base);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) {
      throw AiException(tr('Alamat API tidak valid.', 'The API address is invalid.'));
    }
    if (uri.scheme == 'https') return;
    final h = uri.host;
    final local = h == 'localhost' ||
        h == '127.0.0.1' ||
        h == '10.0.2.2' ||
        RegExp(r'^(10|192\.168|172\.(1[6-9]|2\d|3[01]))\.').hasMatch(h);
    if (uri.scheme == 'http' && local) return;
    throw AiException(tr(
        'Alamat API harus diawali https:// supaya key tidak terkirim tanpa enkripsi.',
        'The API address must start with https:// so the key is never sent unencrypted.'));
  }

  static Future<http.Response> _post(
    Uri uri,
    Map<String, String> headers,
    Map<String, Object?> body,
    http.Client? client,
  ) async {
    final c = client ?? http.Client();
    try {
      return await c
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(_timeout);
    } on TimeoutException {
      throw AiException(tr('Permintaan melebihi batas waktu. Coba lagi.',
          'The request timed out. Try again.'));
    } on SocketException {
      throw AiException(tr('Tidak bisa terhubung ke penyedia. Periksa koneksi internet.',
          'Could not reach the provider. Check your internet connection.'));
    } on http.ClientException {
      throw AiException(tr('Tidak bisa terhubung ke penyedia. Periksa koneksi internet.',
          'Could not reach the provider. Check your internet connection.'));
    } finally {
      if (client == null) c.close();
    }
  }

  static void _check(http.Response res) {
    final code = res.statusCode;
    if (code >= 200 && code < 300) return;
    final String msg;
    if (code == 401 || code == 403) {
      msg = tr('API key ditolak oleh penyedia. Periksa key dan penyedia yang dipilih.',
          'The provider rejected the API key. Check the key and selected provider.');
    } else if (code == 404) {
      msg = tr('Model atau alamat API tidak ditemukan. Periksa nama model.',
          'Model or API address not found. Check the model name.');
    } else if (code == 429) {
      msg = tr('Terlalu banyak permintaan atau kuota habis. Coba lagi nanti.',
          'Too many requests or quota exhausted. Try again later.');
    } else if (code >= 500) {
      msg = tr('Layanan penyedia sedang bermasalah. Coba lagi nanti.',
          'The provider is having problems. Try again later.');
    } else {
      msg = tr('Permintaan ditolak (kode $code).', 'Request rejected (code $code).');
    }
    final detail = _errorDetail(res);
    throw AiException(detail.isEmpty ? msg : '$msg\n$detail');
  }

  static String _errorDetail(http.Response res) {
    try {
      dynamic d = jsonDecode(utf8.decode(res.bodyBytes));
      if (d is List && d.isNotEmpty) d = d.first;
      if (d is Map) {
        final e = d['error'];
        if (e is Map && e['message'] is String) return _clip(e['message'] as String);
        if (e is String) return _clip(e);
        if (d['message'] is String) return _clip(d['message'] as String);
      }
    } catch (_) {
      // Isi galat bukan JSON: abaikan, pesan umum sudah cukup.
    }
    return '';
  }

  static String _clip(String s) {
    final t = s.trim();
    return t.length > 200 ? '${t.substring(0, 200)}…' : t;
  }

  static dynamic _decode(http.Response res) {
    try {
      return jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw AiException(tr('Balasan penyedia tidak bisa dibaca.',
          'The provider reply could not be read.'));
    }
  }

  static String _parseOpenAi(http.Response res) {
    final data = _decode(res);
    if (data is Map) {
      final choices = data['choices'];
      if (choices is List && choices.isNotEmpty && choices.first is Map) {
        final message = (choices.first as Map)['message'];
        if (message is Map) {
          final content = message['content'];
          if (content is String) return content.trim();
          if (content is List) {
            return content
                .whereType<Map>()
                .map((p) => p['text'])
                .whereType<String>()
                .join()
                .trim();
          }
        }
      }
    }
    return '';
  }

  static String _parseAnthropic(http.Response res) {
    final data = _decode(res);
    if (data is Map && data['content'] is List) {
      return (data['content'] as List)
          .whereType<Map>()
          .where((b) => b['type'] == 'text')
          .map((b) => b['text'])
          .whereType<String>()
          .join()
          .trim();
    }
    return '';
  }
}
