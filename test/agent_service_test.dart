import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:smart_agent_app/agent_service.dart';
import 'package:smart_agent_app/models.dart';
import 'package:smart_agent_app/storage.dart';

/// خادم وهمي متوافق مع بروتوكول OpenAI لاختبار البث المباشر وحلقة الأدوات.
class _FakeOpenAiServer {
  late final HttpServer _server;
  final void Function(HttpRequest request, String body) onChatCompletion;

  _FakeOpenAiServer({required this.onChatCompletion});

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      if (request.uri.path.endsWith('/chat/completions')) {
        onChatCompletion(request, body);
      } else {
        request.response.statusCode = 404;
        await request.response.close();
      }
    });
  }

  int get port => _server.port;

  Future<void> stop() async {
    await _server.close(force: true);
  }
}

Future<void> _sendJson(HttpResponse res, Map<String, dynamic> payload) async {
  res.statusCode = 200;
  res.headers.contentType = ContentType.json;
  res.write(jsonEncode(payload));
  await res.close();
}

Future<void> _sendSse(HttpResponse res, List<Map<String, dynamic>> chunks) async {
  res.statusCode = 200;
  res.headers.contentType = ContentType('text', 'event-stream');
  res.headers.set('Cache-Control', 'no-cache');
  for (final chunk in chunks) {
    res.add(utf8.encode('data: ${jsonEncode(chunk)}\n\n'));
  }
  res.add(utf8.encode('data: [DONE]\n\n'));
  await res.flush();
  await res.close();
}

List<Map<String, dynamic>> _textSseChunks(String text) {
  return [
    {
      'choices': [
        {'delta': {'role': 'assistant'}, 'index': 0},
      ],
    },
    {
      'choices': [
        {'delta': {'content': text}, 'index': 0},
      ],
    },
    {
      'choices': [
        {'delta': const {}, 'finish_reason': 'stop', 'index': 0},
      ],
    },
  ];
}

Map<String, dynamic> _textJson(String text) => {
      'choices': [
        {'message': {'role': 'assistant', 'content': text}},
      ],
    };

void main() {
  late _FakeOpenAiServer server;
  late AgentService service;

  setUp(() {
    service = AgentService(
      storage: AgentStorage(),
      onNotesChanged: () {},
      client: http.Client(),
    );
  });

  tearDown(() async {
    await server.stop();
    service.dispose();
  });

  AgentSettings settingsFor() => AgentSettings(
        providerName: 'مخصص',
        baseUrl: 'http://127.0.0.1:${server.port}/v1',
        apiKey: 'test-key',
        model: 'fake-model',
      );

  test('البث المباشر يجمع الأجزاء ويطلق onDelta بكل قطعة', () async {
    server = _FakeOpenAiServer(
      onChatCompletion: (request, body) async {
        await _sendSse(request.response, _textSseChunks('الرد النهائي الكامل'));
      },
    );
    await server.start();

    final deltas = <String>[];
    final result = await service.runAgentTurn(
      settings: settingsFor(),
      history: [
        ChatMessage(
          id: 'u1',
          role: MessageRole.user,
          content: 'سؤال',
          timestamp: DateTime(2026, 1, 1),
        ),
      ],
      persona: AgentPersonas.all.first,
      onToolEvent: (_) {},
      isCancelled: () => false,
      onDelta: deltas.add,
    );

    expect(deltas.join(''), 'الرد النهائي الكامل');
    expect(result.content, 'الرد النهائي الكامل');
    expect(result.toolExecutions, isEmpty);
    expect(result.modelUsed, 'fake-model');
  });

  test('البث يجمع استدعاء الأداة المجزأ ثم ينفذها ويكمل بمقطع نصي', () async {
    server = _FakeOpenAiServer(
      onChatCompletion: (request, body) async {
        final isStream = body.contains('"stream":true');
        final hasToolResult = body.contains('"role":"tool"');
        if (hasToolResult) {
          if (isStream) {
            await _sendSse(request.response, _textSseChunks('ناتج العملية هو 14'));
          } else {
            await _sendJson(request.response, _textJson('ناتج العملية هو 14'));
          }
          return;
        }
        // الطلب الأول: بث استدعاء أداة الحاسبة مجزءاً عبر عدة أجزاء.
        await _sendSse(request.response, [
          {
            'choices': [
              {
                'delta': {
                  'role': 'assistant',
                  'tool_calls': [
                    {
                      'index': 0,
                      'id': 'call_1',
                      'type': 'function',
                      'function': {'name': 'calculate', 'arguments': ''},
                    }
                  ],
                },
                'index': 0,
              },
            ],
          },
          {
            'choices': [
              {
                'delta': {
                  'tool_calls': [
                    {
                      'index': 0,
                      'function': {'arguments': '{"expr'},
                    }
                  ],
                },
                'index': 0,
              },
            ],
          },
          {
            'choices': [
              {
                'delta': {
                  'tool_calls': [
                    {
                      'index': 0,
                      'function': {'arguments': 'ession":"2+3*4"}'},
                    }
                  ],
                },
                'index': 0,
              },
            ],
          },
          {
            'choices': [
              {'delta': const {}, 'finish_reason': 'tool_calls', 'index': 0},
            ],
          },
        ]);
      },
    );
    await server.start();

    final events = <ToolExecution>[];
    final result = await service.runAgentTurn(
      settings: settingsFor(),
      history: [
        ChatMessage(
          id: 'u1',
          role: MessageRole.user,
          content: 'احسب 2+3*4',
          timestamp: DateTime(2026, 1, 1),
        ),
      ],
      persona: AgentPersonas.all.first,
      onToolEvent: events.add,
      isCancelled: () => false,
      onDelta: (_) {},
    );

    expect(result.toolExecutions.length, 1);
    expect(result.toolExecutions.first.name, 'calculate');
    expect(result.toolExecutions.first.status, ToolStatus.success);
    expect(result.toolExecutions.first.resultPreview, contains('14'));
    expect(result.content, 'ناتج العملية هو 14');
    // حدثان لكل أداة: بدء التشغيل ثم الاكتمال
    expect(events.length, 2);
    expect(events.first.status, ToolStatus.running);
    expect(events.last.status, ToolStatus.success);
  });

  test('سرد خطوات الوكيل يتراكم مع الرد النهائي عبر الأدوات', () async {
    server = _FakeOpenAiServer(
      onChatCompletion: (request, body) async {
        final hasToolResult = body.contains('"role":"tool"');
        if (hasToolResult) {
          await _sendJson(request.response, _textJson('إليك الحل النهائي.'));
          return;
        }
        // الخطوة الأولى: سرد نصي + استدعاء أداة الحاسبة.
        await _sendJson(request.response, {
          'choices': [
            {
              'message': {
                'role': 'assistant',
                'content': 'سأحسب الناتج الآن.',
                'tool_calls': [
                  {
                    'id': 'call_1',
                    'type': 'function',
                    'function': {
                      'name': 'calculate',
                      'arguments': '{"expression":"2+3*4"}',
                    },
                  },
                ],
              },
            },
          ],
        });
      },
    );
    await server.start();

    final result = await service.runAgentTurn(
      settings: settingsFor(),
      history: [
        ChatMessage(
          id: 'u1',
          role: MessageRole.user,
          content: 'احسب 2+3*4',
          timestamp: DateTime(2026, 1, 1),
        ),
      ],
      persona: AgentPersonas.all.first,
      onToolEvent: (_) {},
      isCancelled: () => false,
    );

    expect(result.toolExecutions.length, 1);
    // سرد الخطوة السابقة للأداة يبقى محفوظاً ثم يليه الرد النهائي.
    expect(result.content,
        'سأحسب الناتج الآن.\n\nإليك الحل النهائي.');
  });

  test('الرجوع التلقائي للطلب العادي عندما يرفض المزود البث', () async {
    server = _FakeOpenAiServer(
      onChatCompletion: (request, body) async {
        if (body.contains('"stream":true')) {
          request.response.statusCode = 400;
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({
            'error': {'message': 'streaming is not supported on this model'},
          }));
          await request.response.close();
          return;
        }
        await _sendJson(request.response, _textJson('تم عبر الطلب العادي'));
      },
    );
    await server.start();

    var deltaCalled = false;
    final result = await service.runAgentTurn(
      settings: settingsFor(),
      history: [
        ChatMessage(
          id: 'u1',
          role: MessageRole.user,
          content: 'سؤال',
          timestamp: DateTime(2026, 1, 1),
        ),
      ],
      persona: AgentPersonas.all.first,
      onToolEvent: (_) {},
      isCancelled: () => false,
      onDelta: (_) => deltaCalled = true,
    );

    expect(result.content, 'تم عبر الطلب العادي');
    expect(deltaCalled, isFalse);
  });

  test('نموذج بلا أدوات مع تفعيل التبديل التلقائي يهبط للوضع النصي', () async {
    server = _FakeOpenAiServer(
      onChatCompletion: (request, body) async {
        if (body.contains('"tools"')) {
          request.response.statusCode = 400;
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({
            'error': {'message': 'This model does not support tools'},
          }));
          await request.response.close();
          return;
        }
        await _sendJson(request.response, _textJson('وضع نصي فقط'));
      },
    );
    await server.start();

    final result = await service.runAgentTurn(
      settings: settingsFor(), // autoFallbackWithoutTools = true افتراضياً
      history: [
        ChatMessage(
          id: 'u1',
          role: MessageRole.user,
          content: 'سؤال',
          timestamp: DateTime(2026, 1, 1),
        ),
      ],
      persona: AgentPersonas.all.first,
      onToolEvent: (_) {},
      isCancelled: () => false,
    );

    expect(result.content, 'وضع نصي فقط');
    expect(result.notice, contains('التبديل للوضع النصي'));
  });

  test('نموذج بلا أدوات مع تعطيل التبديل التلقائي يرمي خطأ المزود', () async {
    server = _FakeOpenAiServer(
      onChatCompletion: (request, body) async {
        if (body.contains('"tools"')) {
          request.response.statusCode = 400;
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({
            'error': {'message': 'This model does not support tools'},
          }));
          await request.response.close();
          return;
        }
        await _sendJson(request.response, _textJson('وضع نصي فقط'));
      },
    );
    await server.start();

    final settings = settingsFor().copyWith(autoFallbackWithoutTools: false);
    expect(
      () => service.runAgentTurn(
        settings: settings,
        history: [
          ChatMessage(
            id: 'u1',
            role: MessageRole.user,
            content: 'سؤال',
            timestamp: DateTime(2026, 1, 1),
          ),
        ],
        persona: AgentPersonas.all.first,
        onToolEvent: (_) {},
        isCancelled: () => false,
      ),
      throwsA(
        isA<AgentException>().having(
          (e) => e.message,
          'الرسالة',
          contains('This model does not support tools'),
        ),
      ),
    );
  });
}
