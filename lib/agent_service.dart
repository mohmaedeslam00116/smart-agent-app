import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'code_runner.dart';
import 'models.dart';
import 'storage.dart';
import 'tools.dart';

class AgentException implements Exception {
  final String message;
  final bool isNetworkError;
  final bool isCancellation;

  const AgentException(
    this.message, {
    this.isNetworkError = false,
    this.isCancellation = false,
  });

  @override
  String toString() => message;
}

class AgentTurnResult {
  final String content;
  final List<ToolExecution> toolExecutions;
  final String? notice;
  final String modelUsed;

  const AgentTurnResult({
    required this.content,
    required this.toolExecutions,
    required this.modelUsed,
    this.notice,
  });
}

class AgentService {
  final http.Client _client;
  late final AgentToolRegistry _tools;

  AgentService({
    required AgentStorage storage,
    required NotesChangedCallback onNotesChanged,
    http.Client? client,
    CodeRunnerService? codeRunner,
    void Function()? onCodeChanged,
  }) : _client = client ?? http.Client() {
    _tools = AgentToolRegistry(
      client: _client,
      storage: storage,
      onNotesChanged: onNotesChanged,
      codeRunner: codeRunner,
      onCodeChanged: onCodeChanged,
    );
  }

  void dispose() {
    _client.close();
  }

  String _endpoint(AgentSettings settings, String suffix) {
    var base = settings.baseUrl.trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    if (base.endsWith('/chat/completions') && suffix == '/chat/completions') {
      return base;
    }
    if (base.endsWith('/chat/completions')) {
      base = base.substring(0, base.length - '/chat/completions'.length);
    }
    return '$base$suffix';
  }

  Map<String, String> _headers(AgentSettings settings) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${settings.apiKey.trim()}',
    };
    if (settings.baseUrl.contains('openrouter.ai')) {
      headers['HTTP-Referer'] = 'https://github.com/smart-agent-app';
      headers['X-Title'] = 'Smart Agent Android';
    }
    return headers;
  }

  String _buildSystemPrompt(AgentSettings settings, AgentPersona persona) {
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padStart2()}';
    final buffer = StringBuffer()
      ..writeln(persona.systemPrompt.trim())
      ..writeln()
      ..writeln('التاريخ الحالي على الجهاز: $dateStr.');
    if (settings.toolsEnabled) {
      buffer.writeln(
        'لديك أدوات حقيقية متاحة (تشغيل الكود البرمجي الحي في عشرات اللغات، البحث الحي في الويب، قراءة صفحات الويب، ويكيبيديا، الطقس، تحويل العملات، الحاسبة، التاريخ والوقت، محلل النصوص، مكتبة الأكواد المحلية، وإدارة الملاحظات). '
        'استخدمها تلقائياً عند الحاجة، وعند المهام البرمجية نفّذ الكود عبر أداة run_code وتحقق من مخرجاته وأصلح الأخطاء وأعد التنفيذ حتى ينجح بدلاً من التخمين، وابدأ بالبحث في الويب عند سؤالك عن أي أمر حديث قد يتجاوز معرفتك ثم اقرأ الصفحات الأكثر صلة لمزيد من التفاصيل. لا تدّعِ تنفيذ أداة لم تُنفّذ فعلياً.',
      );
    }
    final custom = settings.customSystemPrompt.trim();
    if (custom.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln(custom);
    }
    return buffer.toString().trim();
  }

  Future<AgentTurnResult> runAgentTurn({
    required AgentSettings settings,
    required List<ChatMessage> history,
    required AgentPersona persona,
    required void Function(ToolExecution event) onToolEvent,
    required bool Function() isCancelled,
    void Function(String delta)? onDelta,
  }) async {
    if (!settings.isConfigured) {
      throw const AgentException(
        'يرجى إضافة مفتاح API وعنوان الخادم واسم النموذج من الإعدادات أولاً.',
      );
    }

    final apiMessages = <Map<String, dynamic>>[
      {'role': 'system', 'content': _buildSystemPrompt(settings, persona)},
    ];

    final recentHistory = history.length > 24
        ? history.sublist(history.length - 24)
        : history;
    for (final msg in recentHistory) {
      if (msg.role == MessageRole.system || msg.errorText != null) continue;
      apiMessages.add({
        'role': msg.role == MessageRole.user ? 'user' : 'assistant',
        'content': msg.content,
      });
    }

    var useTools = settings.toolsEnabled;
    String? notice;
    final executedTools = <ToolExecution>[];
    final stepNarrations = <String>[];
    const maxSteps = 14;
    _tools.codeRunnerUrl = settings.codeRunnerUrl;

    void Function()? fallbackHandler;
    if (settings.autoFallbackWithoutTools) {
      fallbackHandler = () {
        useTools = false;
        notice =
            'النموذج الحالي لا يدعم استدعاء الأدوات تلقائياً؛ تم التبديل للوضع النصي.';
      };
    }

    for (var step = 0; step < maxSteps; step++) {
      if (isCancelled()) {
        throw const AgentException(
          'تم إيقاف التوليد بناءً على طلبك.',
          isCancellation: true,
        );
      }

      final responseJson = onDelta == null
          ? await _postChatCompletion(
              settings: settings,
              messages: apiMessages,
              includeTools: useTools,
              onUnsupportedTools: fallbackHandler,
            )
          : await _postChatCompletionStream(
              settings: settings,
              messages: apiMessages,
              includeTools: useTools,
              onDelta: onDelta,
              isCancelled: isCancelled,
              onUnsupportedTools: fallbackHandler,
            );

      if (isCancelled()) {
        throw const AgentException(
          'تم إيقاف التوليد بناءً على طلبك.',
          isCancellation: true,
        );
      }

      final choices = responseJson['choices'] as List<dynamic>?;
      if (choices == null || choices.isEmpty) {
        throw const AgentException('لم يُرجع الخادم أي رد صالح.');
      }

      final firstChoice = choices.first as Map<String, dynamic>;
      final message = firstChoice['message'] as Map<String, dynamic>?;
      if (message == null) {
        throw const AgentException('استجابة الخادم لا تحتوي على رسالة.');
      }

      final toolCalls = message['tool_calls'] as List<dynamic>?;
      if (useTools && toolCalls != null && toolCalls.isNotEmpty) {
        final stepText = _extractTextContent(message['content']);
        if (stepText.trim().isNotEmpty) {
          stepNarrations.add(stepText.trim());
        }
        apiMessages.add({
          'role': 'assistant',
          'content': message['content'],
          'tool_calls': toolCalls,
        });

        for (final rawCall in toolCalls) {
          if (isCancelled()) {
            throw const AgentException(
              'تم إيقاف التوليد بناءً على طلبك.',
              isCancellation: true,
            );
          }
          final call = rawCall as Map<String, dynamic>;
          final callId = call['id']?.toString() ?? AgentStorage.generateId();
          final fn = (call['function'] as Map<String, dynamic>?) ?? {};
          final toolName = fn['name']?.toString() ?? '';
          final rawArgs = fn['arguments']?.toString() ?? '{}';

          Map<String, dynamic> parsedArgs = {};
          try {
            final decoded = jsonDecode(rawArgs);
            if (decoded is Map<String, dynamic>) {
              parsedArgs = decoded;
            }
          } catch (_) {
            parsedArgs = {};
          }

          final runningExec = ToolExecution(
            id: callId,
            name: toolName,
            title: AgentToolRegistry.arabicTitleFor(toolName),
            argsSummary: AgentToolRegistry.summarizeArgs(toolName, parsedArgs),
            status: ToolStatus.running,
          );
          executedTools.add(runningExec);
          onToolEvent(runningExec);

          final result = await _tools.execute(toolName, parsedArgs);
          final hasError = result.containsKey('error');
          final encodedResult = jsonEncode(result);
          final preview = encodedResult.length > 420
              ? '${encodedResult.substring(0, 420)}...'
              : encodedResult;

          final completedExec = runningExec.copyWith(
            status: hasError ? ToolStatus.error : ToolStatus.success,
            resultPreview: preview,
          );
          final idx = executedTools.indexWhere((t) => t.id == callId);
          if (idx != -1) {
            executedTools[idx] = completedExec;
          }
          onToolEvent(completedExec);

          apiMessages.add({
            'role': 'tool',
            'tool_call_id': callId,
            'content': encodedResult,
          });
        }
        continue;
      }

      final content = _extractTextContent(message['content']);
      if (content.trim().isEmpty) {
        return AgentTurnResult(
          content: stepNarrations.isEmpty
              ? 'تم تنفيذ الخطوة دون نص إضافي.'
              : stepNarrations.join('\n\n'),
          toolExecutions: executedTools,
          modelUsed: settings.model,
          notice: notice,
        );
      }

      stepNarrations.add(content.trim());
      return AgentTurnResult(
        content: stepNarrations.join('\n\n'),
        toolExecutions: executedTools,
        modelUsed: settings.model,
        notice: notice,
      );
    }

    // عند بلوغ الحد الأقصى من خطوات الأدوات نطلب ملخصاً نهائياً نظيفاً.
    apiMessages.add({
      'role': 'user',
      'content':
          'وصلت إلى الحد الأقصى من خطوات الأدوات. لخّص ما أنجزته والنتائج النهائية التي حصلت عليها حتى الآن بشكل واضح ومفيد للمستخدم.',
    });
    final finalJson = onDelta == null
        ? await _postChatCompletion(
            settings: settings,
            messages: apiMessages,
            includeTools: false,
          )
        : await _postChatCompletionStream(
            settings: settings,
            messages: apiMessages,
            includeTools: false,
            onDelta: onDelta,
            isCancelled: isCancelled,
          );
    final choices = finalJson['choices'] as List<dynamic>?;
    final msg = choices != null && choices.isNotEmpty
        ? (choices.first as Map<String, dynamic>)['message']
            as Map<String, dynamic>?
        : null;
    final text = _extractTextContent(msg?['content']);
    if (text.trim().isNotEmpty) {
      stepNarrations.add(text.trim());
    }
    final finalContent = stepNarrations.join('\n\n');
    return AgentTurnResult(
      content: finalContent.trim().isEmpty
          ? 'وصل الوكيل إلى الحد الأقصى من خطوات الأدوات.'
          : finalContent,
      toolExecutions: executedTools,
      modelUsed: settings.model,
      notice: notice,
    );
  }

  String _extractTextContent(dynamic raw) {
    if (raw == null) return '';
    if (raw is String) return raw;
    if (raw is List) {
      final parts = <String>[];
      for (final item in raw) {
        if (item is Map<String, dynamic> && item['text'] is String) {
          parts.add(item['text'] as String);
        }
      }
      return parts.join('\n');
    }
    return raw.toString();
  }

  Future<Map<String, dynamic>> _postChatCompletion({
    required AgentSettings settings,
    required List<Map<String, dynamic>> messages,
    required bool includeTools,
    void Function()? onUnsupportedTools,
  }) async {
    final uri = Uri.tryParse(_endpoint(settings, '/chat/completions'));
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) {
      throw const AgentException(
        'رابط الـ Base URL غير صالح. تأكد من إدخال رابط يبدأ بـ https:// أو http://.',
      );
    }

    final body = <String, dynamic>{
      'model': settings.model.trim(),
      'messages': messages,
      'temperature': settings.temperature,
    };

    if (includeTools) {
      body['tools'] = _tools.openAiToolSchemas;
      body['tool_choice'] = 'auto';
    }

    late http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: _headers(settings),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 50));
    } on SocketException {
      throw const AgentException(
        'لا يوجد اتصال بالإنترنت أو تعذر الوصول للخادم. تحقق من الشبكة.',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const AgentException(
        'انتهت مهلة الاتصال بالخادم. حاول مرة أخرى.',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw const AgentException(
        'تعذر إتمام الاتصال بالخادم. تحقق من الإنترنت أو الرابط.',
        isNetworkError: true,
      );
    }

    final decodedBody = utf8.decode(response.bodyBytes);

    if (response.statusCode == 400 && includeTools && onUnsupportedTools != null) {
      final lower = decodedBody.toLowerCase();
      if (lower.contains('tool') || lower.contains('function')) {
        onUnsupportedTools();
        return _postChatCompletion(
          settings: settings,
          messages: messages,
          includeTools: false,
        );
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final parsed = jsonDecode(decodedBody);
      if (parsed is Map<String, dynamic>) {
        return parsed;
      }
      throw const AgentException('تنسيق استجابة الخادم غير متوقع.');
    }

    _throwForStatus(response.statusCode, decodedBody, settings);
  }

  /// يرسل طلب /chat/completions مع البث المباشر (SSE) ويعيد رسالة نهائية
  /// بنفس شكل الاستجابة غير المبثوثة ليستخدمها مسار الأدوات المشترك.
  /// إن لم يدعم المزود البث فيرجع تلقائياً إلى الطلب العادي.
  Future<Map<String, dynamic>> _postChatCompletionStream({
    required AgentSettings settings,
    required List<Map<String, dynamic>> messages,
    required bool includeTools,
    required void Function(String delta) onDelta,
    required bool Function() isCancelled,
    void Function()? onUnsupportedTools,
  }) async {
    final uri = Uri.tryParse(_endpoint(settings, '/chat/completions'));
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) {
      throw const AgentException(
        'رابط الـ Base URL غير صالح. تأكد من إدخال رابط يبدأ بـ https:// أو http://.',
      );
    }

    final body = <String, dynamic>{
      'model': settings.model.trim(),
      'messages': messages,
      'temperature': settings.temperature,
      'stream': true,
    };

    if (includeTools) {
      body['tools'] = _tools.openAiToolSchemas;
      body['tool_choice'] = 'auto';
    }

    final request = http.Request('POST', uri)
      ..headers.addAll(_headers(settings))
      ..body = jsonEncode(body);

    late http.StreamedResponse response;
    try {
      response = await _client.send(request).timeout(
        const Duration(seconds: 50),
      );
    } on SocketException {
      throw const AgentException(
        'لا يوجد اتصال بالإنترنت أو تعذر الوصول للخادم. تحقق من الشبكة.',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const AgentException(
        'انتهت مهلة الاتصال بالخادم. حاول مرة أخرى.',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw const AgentException(
        'تعذر إتمام الاتصال بالخادم. تحقق من الإنترنت أو الرابط.',
        isNetworkError: true,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final decodedBody = await response.stream.bytesToString();
      final lower = decodedBody.toLowerCase();
      if (lower.contains('stream')) {
        // المزود لا يدعم البث: أعد المحاولة بالطلب العادي.
        return _postChatCompletion(
          settings: settings,
          messages: messages,
          includeTools: includeTools,
          onUnsupportedTools: onUnsupportedTools,
        );
      }
      if (response.statusCode == 400 &&
          includeTools &&
          onUnsupportedTools != null &&
          (lower.contains('tool') || lower.contains('function'))) {
        onUnsupportedTools();
        return _postChatCompletion(
          settings: settings,
          messages: messages,
          includeTools: false,
        );
      }
      _throwForStatus(response.statusCode, decodedBody, settings);
    }

    final contentBuffer = StringBuffer();
    final toolBuilders = <int, _StreamToolCallBuilder>{};

    try {
      final lines = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .timeout(const Duration(seconds: 90));
      await for (final line in lines) {
        if (isCancelled()) {
          throw const AgentException(
            'تم إيقاف التوليد بناءً على طلبك.',
            isCancellation: true,
          );
        }
        if (!line.startsWith('data:')) continue;
        final payload = line.substring(5).trim();
        if (payload.isEmpty) continue;
        if (payload == '[DONE]') break;

        final Map<String, dynamic> chunk;
        try {
          final decoded = jsonDecode(payload);
          if (decoded is! Map<String, dynamic>) continue;
          chunk = decoded;
        } catch (_) {
          continue; // تجاهل الأسطر غير المكتملة.
        }

        final chunkError = chunk['error'];
        if (chunkError is Map<String, dynamic> &&
            chunkError['message'] is String) {
          throw AgentException(chunkError['message'] as String);
        }

        final choices = chunk['choices'] as List<dynamic>?;
        if (choices == null || choices.isEmpty) continue;
        final first = choices.first;
        if (first is! Map<String, dynamic>) continue;
        final delta = (first['delta'] as Map<String, dynamic>?) ?? const {};

        final contentPiece = delta['content'];
        if (contentPiece is String && contentPiece.isNotEmpty) {
          contentBuffer.write(contentPiece);
          onDelta(contentPiece);
        }

        final toolCallDeltas = delta['tool_calls'];
        if (toolCallDeltas is List) {
          for (final rawTc in toolCallDeltas) {
            if (rawTc is! Map<String, dynamic>) continue;
            final idx = (rawTc['index'] as num?)?.toInt() ?? 0;
            final builder =
                toolBuilders.putIfAbsent(idx, _StreamToolCallBuilder.new);
            final id = rawTc['id'];
            if (id is String && id.isNotEmpty) builder.id = id;
            final type = rawTc['type'];
            if (type is String && type.isNotEmpty) builder.type = type;
            final fn = rawTc['function'];
            if (fn is Map<String, dynamic>) {
              final name = fn['name'];
              if (name is String && name.isNotEmpty) {
                builder.name = builder.name == null
                    ? name
                    : '${builder.name}$name';
              }
              final argsPiece = fn['arguments'];
              if (argsPiece is String && argsPiece.isNotEmpty) {
                builder.arguments = '${builder.arguments ?? ''}$argsPiece';
              }
            }
          }
        }
      }
    } on SocketException {
      throw const AgentException(
        'انقطع الاتصال بالإنترنت أثناء استلام الرد. تحقق من الشبكة وحاول مرة أخرى.',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw const AgentException(
        'انقطع الاتصال بالخادم أثناء استلام الرد.',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const AgentException(
        'انتهت مهلة استلام الرد من الخادم. حاول مرة أخرى.',
        isNetworkError: true,
      );
    }

    final message = <String, dynamic>{'content': contentBuffer.toString()};
    if (toolBuilders.isNotEmpty) {
      final sortedIndexes = toolBuilders.keys.toList()..sort();
      message['tool_calls'] = [
        for (final i in sortedIndexes)
          {
            'id': toolBuilders[i]!.id ?? AgentStorage.generateId(),
            'type': toolBuilders[i]!.type ?? 'function',
            'function': {
              'name': toolBuilders[i]!.name ?? '',
              'arguments': toolBuilders[i]!.arguments ?? '{}',
            },
          },
      ];
    }

    return {
      'choices': [
        {'message': message},
      ],
    };
  }

  Never _throwForStatus(
    int statusCode,
    String decodedBody,
    AgentSettings settings,
  ) {
    final apiError = _extractApiError(decodedBody);
    switch (statusCode) {
      case 401:
        throw const AgentException(
          'مفتاح API غير صالح أو غير مصرّح به. راجع المفتاح في الإعدادات.',
        );
      case 403:
        throw AgentException(
          apiError ?? 'الوصول مرفوض من المزود (403). تحقق من صلاحيات المفتاح أو النموذج.',
        );
      case 404:
        throw AgentException(
          apiError ??
              'لم يتم العثور على المسار أو النموذج "${settings.model}". تحقق من الرابط واسم النموذج.',
        );
      case 429:
        throw AgentException(
          apiError ??
              'تم تجاوز حد الطلبات أو الرصيد لدى المزود (429). انتظر قليلاً ثم أعد المحاولة.',
        );
      default:
        if (statusCode >= 500) {
          throw AgentException(
            'خطأ مؤقت في خادم المزود ($statusCode). حاول بعد قليل.',
            isNetworkError: true,
          );
        }
        throw AgentException(
          apiError ?? 'فشل الطلب برمز حالة $statusCode.',
        );
    }
  }

  String? _extractApiError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final err = decoded['error'];
        if (err is Map<String, dynamic> && err['message'] is String) {
          return err['message'] as String;
        }
        if (err is String && err.isNotEmpty) return err;
        if (decoded['message'] is String) return decoded['message'] as String;
      }
    } catch (_) {
      // Ignore non-JSON error body.
    }
    return null;
  }

  Future<List<String>> fetchModels(AgentSettings settings) async {
    final uri = Uri.tryParse(_endpoint(settings, '/models'));
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) {
      throw const AgentException('رابط الـ Base URL غير صالح.');
    }

    late http.Response response;
    try {
      response = await _client
          .get(uri, headers: _headers(settings))
          .timeout(const Duration(seconds: 15));
    } on SocketException {
      throw const AgentException(
        'لا يوجد اتصال بالإنترنت أو تعذر الوصول للخادم.',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const AgentException('انتهت مهلة جلب قائمة النماذج.', isNetworkError: true);
    } on http.ClientException {
      throw const AgentException('تعذر الاتصال بالخادم.', isNetworkError: true);
    }

    final decodedBody = utf8.decode(response.bodyBytes);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AgentException(
        _extractApiError(decodedBody) ??
            'تعذر جلب النماذج (رمز ${response.statusCode}).',
      );
    }

    final parsed = jsonDecode(decodedBody);
    final list = <String>[];
    if (parsed is Map<String, dynamic> && parsed['data'] is List) {
      for (final item in parsed['data'] as List) {
        if (item is Map<String, dynamic> && item['id'] is String) {
          list.add(item['id'] as String);
        }
      }
    }
    list.sort();
    return list;
  }

  Future<String> testConnection(AgentSettings settings) async {
    if (!settings.isConfigured) {
      throw const AgentException('أدخل مفتاح API والرابط واسم النموذج أولاً.');
    }
    final sw = Stopwatch()..start();
    await _postChatCompletion(
      settings: settings.copyWith(temperature: 0.0),
      messages: [
        {'role': 'user', 'content': 'قل: تم'},
      ],
      includeTools: false,
    );
    sw.stop();
    return 'الاتصال ناجح! زمن الاستجابة: ${sw.elapsedMilliseconds} مللي ثانية.';
  }
}

extension _PadStartExt on String {
  String padStart2() => padLeft(2, '0');
}

/// جامع تدريجي لاستدعاء أداة واحدة أثناء البث المباشر؛
/// تصل الحقول عبر عدة أجزاء (chunks) فتُجمّع هنا حتى يكتمل التدفق.
class _StreamToolCallBuilder {
  String? id;
  String? type;
  String? name;
  String? arguments;
}
