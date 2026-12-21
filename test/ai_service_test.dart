import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ledga/data/ai/ai_models.dart';
import 'package:ledga/data/ai/ai_service.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const user = AiMessage(AiRole.user, 'Halo');

  test('format OpenAI: alamat, header, pesan sistem, dan balasan', () async {
    late http.Request seen;
    final client = MockClient((req) async {
      seen = req;
      return _json({
        'choices': [
          {
            'message': {'content': '  Halo juga  '},
          },
        ],
      });
    });
    final reply = await AiService.complete(
      config: const AiConfig(providerId: 'openai', model: 'gpt-x'),
      apiKey: 'sk-test',
      history: const [user],
      system: 'Sistem',
      client: client,
    );
    expect(reply, 'Halo juga');
    expect(seen.url.toString(), 'https://api.openai.com/v1/chat/completions');
    expect(seen.headers['Authorization'], 'Bearer sk-test');
    final body = jsonDecode(seen.body) as Map<String, dynamic>;
    expect(body['model'], 'gpt-x');
    final messages = body['messages'] as List;
    expect((messages.first as Map)['role'], 'system');
    expect((messages.last as Map)['content'], 'Halo');
  });

  test('format Claude: header x-api-key dan teks digabung', () async {
    late http.Request seen;
    final client = MockClient((req) async {
      seen = req;
      return _json({
        'content': [
          {'type': 'text', 'text': 'Satu '},
          {'type': 'text', 'text': 'dua'},
        ],
      });
    });
    final reply = await AiService.complete(
      config: const AiConfig(providerId: 'claude', model: 'claude-x'),
      apiKey: 'ant-test',
      history: const [user],
      system: 'Sistem',
      client: client,
    );
    expect(reply, 'Satu dua');
    expect(seen.url.path, '/v1/messages');
    expect(seen.headers['x-api-key'], 'ant-test');
    final body = jsonDecode(seen.body) as Map<String, dynamic>;
    expect(body['system'], 'Sistem');
    expect(body['max_tokens'], isA<int>());
  });

  test('pesan berurutan dari peran sama digabung', () async {
    late http.Request seen;
    final client = MockClient((req) async {
      seen = req;
      return _json({
        'choices': [
          {
            'message': {'content': 'ok'},
          },
        ],
      });
    });
    await AiService.complete(
      config: const AiConfig(providerId: 'openai', model: 'm'),
      apiKey: 'k',
      history: const [
        AiMessage(AiRole.user, 'A'),
        AiMessage(AiRole.user, 'B'),
      ],
      client: client,
    );
    final messages = (jsonDecode(seen.body) as Map)['messages'] as List;
    expect(messages.length, 1);
    expect((messages.first as Map)['content'], 'A\n\nB');
  });

  test('401 dilaporkan sebagai AiException beserta rincian penyedia', () async {
    final client = MockClient((req) async => _json({
          'error': {'message': 'Incorrect API key provided'},
        }, 401));
    expect(
      () => AiService.complete(
        config: const AiConfig(providerId: 'openai', model: 'm'),
        apiKey: 'salah',
        history: const [user],
        client: client,
      ),
      throwsA(isA<AiException>().having(
          (e) => e.message, 'message', contains('Incorrect API key'))),
    );
  });

  test('alamat http ditolak kecuali ke komputer sendiri', () async {
    final client = MockClient((req) async => _json({
          'choices': [
            {
              'message': {'content': 'ok'},
            },
          ],
        }));
    expect(
      () => AiService.complete(
        config: const AiConfig(
            providerId: 'custom', model: 'm', baseUrl: 'http://example.com/v1'),
        apiKey: 'k',
        history: const [user],
        client: client,
      ),
      throwsA(isA<AiException>()),
    );
    final reply = await AiService.complete(
      config: const AiConfig(
          providerId: 'custom',
          model: 'm',
          baseUrl: 'http://localhost:11434/v1'),
      apiKey: 'k',
      history: const [user],
      client: client,
    );
    expect(reply, 'ok');
  });
}
