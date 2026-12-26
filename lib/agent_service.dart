import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'models.dart';
import 'storage.dart';
import 'tools.dart';

class AgentException implements Exception {
  final String message;
  final bool isNetworkError;

  const AgentException(this.message, {this.isNetworkError = false});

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
  final AgentToolRegistry _tools;

  AgentService({
    required AgentStorage storage,
    required NotesChangedCallback onNotesChanged,
    http.Client? client,
  }) : _client = client ?? http.Client() {
    _tools = AgentToolRegistry(
      client: _client,
      storage: storage,
      onNotesChanged: onNotesChanged,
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
        'لديك أدوات حقيقية متاحة (ويكيبيديا، الطقس، تحويل العملات، الحاسبة، التاريخ والوقت، محلل النصوص، وإدارة الملاحظات المحلية). '
        'استخدمها تلقائياً عند الحاجة لبيانات حية أو حسابات دقيقة أو حفظ ملاحظات، ولا تدّعِ تنفيذ أداة لم تُنفّذ فعلياً.',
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
    const maxSteps = 5;

    for (var step = 0; step < maxSteps; step++) {
      if (isCancelled()) {
        throw const AgentException('تم إيقاف التوليد بناءً على طلبك.');
      }

      final responseJson = await _postChatCompletion(
        settings: settings,
        messages: apiMessages,
        includeTools: useTools,
        onUnsupportedTools: () {
          useTools = false;
          notice =
              'النموذج الحالي لا يدعم استدعاء الأدوات تلقائياً؛ تم التبديل للوضع النصي.';
        },
      );

      if (isCancelled()) {
        throw const AgentException('تم إيقاف التوليد بناءً على طلبك.');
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
        apiMessages.add({
          'role': 'assistant',
          'content': message['content'],
          'tool_calls': toolCalls,
        });

        for (final rawCall in toolCalls) {
          if (isCancelled()) {
            throw const AgentException('تم إيقاف التوليد بناءً على طلبك.');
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
          content: 'تم تنفيذ الخطوة دون نص إضافي.',
          toolExecutions: executedTools,
          modelUsed: settings.model,
          notice: notice,
        );
      }

      return AgentTurnResult(
        content: content.trim(),
        toolExecutions: executedTools,
        modelUsed: settings.model,
        notice: notice,
      );
    }

    // If max tool steps reached, request a clean final summary without more tools.
    apiMessages.add({
      'role': 'user',
      'content': 'لخّص النتائج التي حصلت عليها حتى الآن بشكل واضح للمستخدم.',
    });
    final finalJson = await _postChatCompletion(
      settings: settings,
      messages: apiMessages,
      includeTools: false,
    );
    final choices = finalJson['choices'] as List<dynamic>?;
    final msg = choices != null && choices.isNotEmpty
        ? (choices.first as Map<String, dynamic>)['message']
            as Map<String, dynamic>?
        : null;
    final text = _extractTextContent(msg?['content']);
    return AgentTurnResult(
      content: text.trim().isEmpty
          ? 'وصل الوكيل إلى الحد الأقصى من خطوات الأدوات.'
          : text.trim(),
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

    final apiError = _extractApiError(decodedBody);
    switch (response.statusCode) {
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
        if (response.statusCode >= 500) {
          throw AgentException(
            'خطأ مؤقت في خادم المزود (${response.statusCode}). حاول بعد قليل.',
            isNetworkError: true,
          );
        }
        throw AgentException(
          apiError ?? 'فشل الطلب برمز حالة ${response.statusCode}.',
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
