import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ledga/data/ai/ai_models.dart';
import 'package:ledga/data/ai/ai_service.dart';
import 'package:ledga/data/ai/ai_tools.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

class _FakeTools implements AiToolbox {
  final calls = <String>[];

  @override
  List<AiToolSpec> get specs => const [
        AiToolSpec(
          name: 'get_overview',
          description: 'd',
          parameters: {'type': 'object', 'properties': <String, Object?>{}},
        ),
      ];

  @override
  Future<String> call(String name, Map<String, dynamic> args) async {
    calls.add('$name:${jsonEncode(args)}');
    return '{"total":123}';
  }
}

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

  test('alat format OpenAI: AI minta alat lalu menjawab', () async {
    final bodies = <Map<String, dynamic>>[];
    var n = 0;
    final client = MockClient((req) async {
      bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
      n++;
      if (n == 1) {
        return _json({
          'choices': [
            {
              'message': {
                'role': 'assistant',
                'content': null,
                'tool_calls': [
                  {
                    'id': 'call_1',
                    'type': 'function',
                    'function': {
                      'name': 'get_overview',
                      'arguments': '{"period":"this_month"}',
                    },
                  },
                ],
              },
            },
          ],
        });
      }
      return _json({
        'choices': [
          {
            'message': {'content': 'Total 123'},
          },
        ],
      });
    });
    final tools = _FakeTools();
    final used = <String>[];
    final reply = await AiService.complete(
      config: const AiConfig(providerId: 'openai', model: 'm'),
      apiKey: 'k',
      history: const [user],
      tools: tools,
      onTool: used.add,
      client: client,
    );
    expect(reply, 'Total 123');
    expect(tools.calls, ['get_overview:{"period":"this_month"}']);
    expect(used, ['get_overview']);
    expect(bodies.first['tools'], isNotNull);
    final last = (bodies.last['messages'] as List).last as Map;
    expect(last['role'], 'tool');
    expect(last['tool_call_id'], 'call_1');
    expect(last['content'], '{"total":123}');
  });

  test('alat format Claude: tool_use lalu tool_result', () async {
    final bodies = <Map<String, dynamic>>[];
    var n = 0;
    final client = MockClient((req) async {
      bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
      n++;
      if (n == 1) {
        return _json({
          'content': [
            {'type': 'text', 'text': 'Cek dulu'},
            {
              'type': 'tool_use',
              'id': 'tu_1',
              'name': 'get_overview',
              'input': <String, Object?>{},
            },
          ],
        });
      }
      return _json({
        'content': [
          {'type': 'text', 'text': 'Selesai'},
        ],
      });
    });
    final tools = _FakeTools();
    final reply = await AiService.complete(
      config: const AiConfig(providerId: 'claude', model: 'm'),
      apiKey: 'k',
      history: const [user],
      tools: tools,
      client: client,
    );
    expect(reply, 'Selesai');
    expect(tools.calls.length, 1);
    final first = bodies.first['tools'] as List;
    expect((first.first as Map)['input_schema'], isA<Map>());
    final last = (bodies.last['messages'] as List).last as Map;
    expect(last['role'], 'user');
    final block = (last['content'] as List).first as Map;
    expect(block['type'], 'tool_result');
    expect(block['tool_use_id'], 'tu_1');
  });

  test('model tanpa dukungan alat: diulang tanpa alat', () async {
    final bodies = <Map<String, dynamic>>[];
    var n = 0;
    final client = MockClient((req) async {
      bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
      n++;
      if (n == 1) {
        return _json({
          'error': {'message': 'tools not supported'},
        }, 400);
      }
      return _json({
        'choices': [
          {
            'message': {'content': 'ok'},
          },
        ],
      });
    });
    final reply = await AiService.complete(
      config: const AiConfig(providerId: 'openai', model: 'm'),
      apiKey: 'k',
      history: const [user],
      tools: _FakeTools(),
      client: client,
    );
    expect(reply, 'ok');
    expect(bodies.first.containsKey('tools'), isTrue);
    expect(bodies.last.containsKey('tools'), isFalse);
  });

  group('resolveAiRange', () {
    final now = DateTime(2026, 12, 21); // Senin

    test('bulan ini dan bulan lalu', () {
      final m = resolveAiRange(period: 'this_month', now: now)!;
      expect(m.startIso, '2026-12-01');
      expect(m.endIso, '2026-12-31');
      final l = resolveAiRange(period: 'last_month', now: now)!;
      expect(l.startIso, '2026-11-01');
      expect(l.endIso, '2026-11-30');
    });

    test('minggu ini mulai Senin', () {
      final w = resolveAiRange(period: 'this_week', now: now)!;
      expect(w.startIso, '2026-12-21');
      expect(w.endIso, '2026-12-27');
    });

    test('tanggal eksplisit mengalahkan period', () {
      final r = resolveAiRange(
          period: 'this_month',
          startDate: '2026-01-05',
          endDate: '2026-01-10',
          now: now)!;
      expect(r.startIso, '2026-01-05');
      expect(r.endIso, '2026-01-10');
      expect(r.contains(DateTime(2026, 1, 10, 23, 59)), isTrue);
      expect(r.contains(DateTime(2026, 1, 11)), isFalse);
    });

    test('all, fallback, dan masukan tidak valid', () {
      expect(resolveAiRange(period: 'all', now: now), isNull);
      expect(resolveAiRange(now: now), isNull);
      expect(resolveAiRange(fallback: 'this_year', now: now)!.startIso,
          '2026-01-01');
      expect(() => resolveAiRange(period: 'minggu_depan', now: now),
          throwsFormatException);
      expect(() => resolveAiRange(startDate: '05/01/2026', now: now),
          throwsFormatException);
    });
  });
}
