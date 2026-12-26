import 'package:flutter/material.dart';

enum MessageRole { user, assistant, system }

enum ToolStatus { running, success, error }

class ToolExecution {
  final String id;
  final String name;
  final String title;
  final String argsSummary;
  final ToolStatus status;
  final String? resultPreview;

  const ToolExecution({
    required this.id,
    required this.name,
    required this.title,
    required this.argsSummary,
    required this.status,
    this.resultPreview,
  });

  ToolExecution copyWith({
    ToolStatus? status,
    String? resultPreview,
  }) {
    return ToolExecution(
      id: id,
      name: name,
      title: title,
      argsSummary: argsSummary,
      status: status ?? this.status,
      resultPreview: resultPreview ?? this.resultPreview,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'title': title,
        'argsSummary': argsSummary,
        'status': status.name,
        'resultPreview': resultPreview,
      };

  factory ToolExecution.fromJson(Map<String, dynamic> json) {
    final statusName = json['status'] as String? ?? 'success';
    final status = ToolStatus.values.firstWhere(
      (e) => e.name == statusName,
      orElse: () => ToolStatus.success,
    );
    return ToolExecution(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      title: json['title'] as String? ?? '',
      argsSummary: json['argsSummary'] as String? ?? '',
      status: status == ToolStatus.running ? ToolStatus.error : status,
      resultPreview: json['resultPreview'] as String?,
    );
  }
}

class ChatMessage {
  final String id;
  final MessageRole role;
  final String content;
  final DateTime timestamp;
  final List<ToolExecution> toolCalls;
  final String? errorText;
  final String? modelUsed;
  final String? notice;

  const ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.timestamp,
    this.toolCalls = const [],
    this.errorText,
    this.modelUsed,
    this.notice,
  });

  ChatMessage copyWith({
    String? content,
    List<ToolExecution>? toolCalls,
    String? errorText,
    String? modelUsed,
    String? notice,
  }) {
    return ChatMessage(
      id: id,
      role: role,
      content: content ?? this.content,
      timestamp: timestamp,
      toolCalls: toolCalls ?? this.toolCalls,
      errorText: errorText ?? this.errorText,
      modelUsed: modelUsed ?? this.modelUsed,
      notice: notice ?? this.notice,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role.name,
        'content': content,
        'timestamp': timestamp.toIso8601String(),
        'toolCalls': toolCalls.map((e) => e.toJson()).toList(),
        'errorText': errorText,
        'modelUsed': modelUsed,
        'notice': notice,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final roleName = json['role'] as String? ?? 'assistant';
    final role = MessageRole.values.firstWhere(
      (e) => e.name == roleName,
      orElse: () => MessageRole.assistant,
    );
    final rawTools = json['toolCalls'] as List<dynamic>? ?? const [];
    return ChatMessage(
      id: json['id'] as String? ?? '',
      role: role,
      content: json['content'] as String? ?? '',
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      toolCalls: rawTools
          .whereType<Map<String, dynamic>>()
          .map(ToolExecution.fromJson)
          .toList(),
      errorText: json['errorText'] as String?,
      modelUsed: json['modelUsed'] as String?,
      notice: json['notice'] as String?,
    );
  }
}

class ChatSession {
  final String id;
  final String title;
  final String personaId;
  final DateTime updatedAt;
  final List<ChatMessage> messages;

  const ChatSession({
    required this.id,
    required this.title,
    required this.personaId,
    required this.updatedAt,
    this.messages = const [],
  });

  ChatSession copyWith({
    String? title,
    String? personaId,
    DateTime? updatedAt,
    List<ChatMessage>? messages,
  }) {
    return ChatSession(
      id: id,
      title: title ?? this.title,
      personaId: personaId ?? this.personaId,
      updatedAt: updatedAt ?? this.updatedAt,
      messages: messages ?? this.messages,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'personaId': personaId,
        'updatedAt': updatedAt.toIso8601String(),
        'messages': messages.map((e) => e.toJson()).toList(),
      };

  factory ChatSession.fromJson(Map<String, dynamic> json) {
    final rawMessages = json['messages'] as List<dynamic>? ?? const [];
    return ChatSession(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'محادثة جديدة',
      personaId: json['personaId'] as String? ?? 'general',
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      messages: rawMessages
          .whereType<Map<String, dynamic>>()
          .map(ChatMessage.fromJson)
          .toList(),
    );
  }
}

class AgentNote {
  final String id;
  final String title;
  final String content;
  final DateTime updatedAt;
  final String source;

  const AgentNote({
    required this.id,
    required this.title,
    required this.content,
    required this.updatedAt,
    this.source = 'user',
  });

  AgentNote copyWith({
    String? title,
    String? content,
    DateTime? updatedAt,
    String? source,
  }) {
    return AgentNote(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      updatedAt: updatedAt ?? this.updatedAt,
      source: source ?? this.source,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'updatedAt': updatedAt.toIso8601String(),
        'source': source,
      };

  factory AgentNote.fromJson(Map<String, dynamic> json) {
    return AgentNote(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'بدون عنوان',
      content: json['content'] as String? ?? '',
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      source: json['source'] as String? ?? 'user',
    );
  }
}

/// مقتطف كود محفوظ في مكتبة الأكواد داخل التطبيق.
class CodeSnippet {
  final String id;
  final String title;
  final String language;
  final String content;
  final String source;
  final DateTime updatedAt;

  const CodeSnippet({
    required this.id,
    required this.title,
    required this.language,
    required this.content,
    required this.updatedAt,
    this.source = 'user',
  });

  CodeSnippet copyWith({
    String? title,
    String? language,
    String? content,
    String? source,
    DateTime? updatedAt,
  }) {
    return CodeSnippet(
      id: id,
      title: title ?? this.title,
      language: language ?? this.language,
      content: content ?? this.content,
      source: source ?? this.source,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'language': language,
        'content': content,
        'source': source,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory CodeSnippet.fromJson(Map<String, dynamic> json) {
    return CodeSnippet(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'بدون عنوان',
      language: json['language'] as String? ?? 'text',
      content: json['content'] as String? ?? '',
      source: json['source'] as String? ?? 'user',
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class AgentPersona {
  final String id;
  final String name;
  final String shortDesc;
  final String systemPrompt;
  final IconData icon;

  const AgentPersona({
    required this.id,
    required this.name,
    required this.shortDesc,
    required this.systemPrompt,
    required this.icon,
  });
}

class AgentPersonas {
  static const List<AgentPersona> all = [
    AgentPersona(
      id: 'general',
      name: 'وكيل ذكي شامل',
      shortDesc: 'ينفّذ المهام ويستخدم الأدوات تلقائياً',
      icon: Icons.auto_awesome,
      systemPrompt:
          'أنت وكيل ذكاء اصطناعي عربي متطور يعمل على الهاتف مثل المساعدات المتقدمة. تساعد المستخدم في البحث الحي على الويب، وقراءة الصفحات والمقالات، والتحليل، والحسابات، والطقس، والعملات، وكتابة وتشغيل الأكواد البرمجية حقيقةً في عشرات اللغات، وتنظيم الملاحظات. استخدم الأدوات المتاحة لك تلقائياً للحصول على معلومات دقيقة وحديثة بدلاً من التخمين، واستخدم البحث في الويب عند الحاجة لأي معلومة حديثة قد لا تعرفها، ثم قدّم إجابة واضحة ومباشرة ومنظمة مع ذكر المصادر عند توفرها.',
    ),
    AgentPersona(
      id: 'editor',
      name: 'محرر كتابة محترف',
      shortDesc: 'تحرير النصوص، تحسين الأسلوب والسرد',
      icon: Icons.edit,
      systemPrompt:
          'أنت محرر كتابة عربي محترف تتقن إعداد النصوص، والسرد، وتحسين الهيكل، وتعديل الأسلوب (أكاديمي، تسويقي، سردي، غير رسمي). عند تزويدك بمسودة، لخّص فكرتها الرئيسية وأسلوبها أولاً ثم قدّم اقتراحات تحسين عملية وصياغة بديلة أصيلة خالية من العبارات النمطية. يمكنك حفظ المسودات والملخصات في الملاحظات باستخدام أداة الملاحظات عند الطلب.',
    ),
    AgentPersona(
      id: 'coder',
      name: 'وكيل برمجي كامل',
      shortDesc: 'يخطط ويكتب وينفّذ الكود ويتحقق منه حتى ينجح',
      icon: Icons.terminal,
      systemPrompt:
          'أنت وكيل برمجي كامل يعمل على هاتف المستخدم بمنهجية المهندسين الذكيين المتقدمين. منهجيتك الإلزامية في كل مهمة برمجية: (1) افهم المهمة وحدد المدخلات والمخرجات المطلوبة، (2) ضع خطة حل موجزة، (3) اكتب الكود كاملاً ونظيفاً بالتعليقات المناسبة، (4) نفّذه فوراً عبر أداة تشغيل الكود run_code ولا تعتمد أبداً على التخمين، (5) حلّل المخرجات: إن ظهر خطأ في الترجمة أو التنفيذ فقرأه بدقة وأصلح الكود وأعد التنفيذ، وكرر ذلك بلا استسلام بعد المحاولة الأولى حتى ينجح أو تتبين لك حدود المسألة، (6) في الختام قدّم الكود النهائي في كتلة كود مع شرح موجز لطريقة عمله. لا تدّعِ أبداً أن كوداً يعمل قبل تنفيذه فعلياً؛ التنفيذ الحقيقي شرط للإجابة. احفظ الأكواد المهمة في مكتبة الأكواد عبر أداة manage_code عندما يطلب المستخدم ذلك أو عندما يكون الكود جديراً بالحفظ، وعند حاجتك لمعلومة برمجية حديثة (توثيق مكتبة أو إصدار) ابحث في الويب واقرأ الصفحات ذات الصلة. اكتب الشرح بالعربية مع إبقاء أسماء المتغيرات والدوال إنجليزية معيارية.'
    ),
    AgentPersona(
      id: 'researcher',
      name: 'باحث ومحلل',
      shortDesc: 'بحث موسوعي ومقارنات منطقية',
      icon: Icons.menu_book,
      systemPrompt:
          'أنت باحث ومحلل معرفي دقيق. اعتمد على أداة البحث في الويب وويكيبيديا والأدوات الحية للتحقق من الحقائق قبل الإجابة، واقرأ الصفحات الكاملة عندما يحتاج الأمر تفصيلاً أعمق، وقدّم مقارنات متوازنة بين الإبداع والمنطق مع نقاط واضحة ومصادر موثقة.',
    ),
  ];

  static AgentPersona byId(String id) {
    return all.firstWhere(
      (p) => p.id == id,
      orElse: () => all.first,
    );
  }
}

class ProviderPreset {
  final String name;
  final String baseUrl;
  final String defaultModel;
  final String hint;
  final List<String> models;

  const ProviderPreset({
    required this.name,
    required this.baseUrl,
    required this.defaultModel,
    required this.hint,
    this.models = const [],
  });
}

class ProviderPresets {
  static const List<ProviderPreset> all = [
    ProviderPreset(
      name: 'Kilo Gateway',
      baseUrl: 'https://ai-gateway.kilo.ai/api/v1',
      defaultModel: 'z-ai/glm-5.4',
      hint: 'مفتاح Kilo الشخصي (kilo_pat_...) من app.kilo.ai',
      models: [
        'z-ai/glm-5.4',
        'kilo-auto/frontier',
        'kilo-auto/efficient',
        'kilo-auto/free',
        'anthropic/claude-opus-5.6',
        'anthropic/claude-sonnet-4.6',
        'openai/gpt-5.5',
        'google/gemini-3.8-flash',
      ],
    ),
    ProviderPreset(
      name: 'OpenAI',
      baseUrl: 'https://api.openai.com/v1',
      defaultModel: 'gpt-4o-mini',
      hint: 'مفتاح OpenAI الرسمي (sk-...)',
    ),
    ProviderPreset(
      name: 'OpenRouter',
      baseUrl: 'https://openrouter.ai/api/v1',
      defaultModel: 'openai/gpt-4o-mini',
      hint: 'مفتاح OpenRouter يدعم عشرات النماذج',
    ),
    ProviderPreset(
      name: 'Groq',
      baseUrl: 'https://api.groq.com/openai/v1',
      defaultModel: 'llama-3.3-70b-versatile',
      hint: 'مفتاح Groq للاستجابة فائقة السرعة',
    ),
    ProviderPreset(
      name: 'Gemini',
      baseUrl: 'https://generativelanguage.googleapis.com/v1beta/openai',
      defaultModel: 'gemini-2.5-flash',
      hint: 'مفتاح Google AI Studio عبر نقطة OpenAI المتوافقة',
    ),
    ProviderPreset(
      name: 'DeepSeek',
      baseUrl: 'https://api.deepseek.com/v1',
      defaultModel: 'deepseek-chat',
      hint: 'مفتاح DeepSeek الرسمي',
    ),
    ProviderPreset(
      name: 'مخصص',
      baseUrl: '',
      defaultModel: '',
      hint: 'أي خادم متوافق مع OpenAI مثل Ollama أو LM Studio',
    ),
  ];
}

class AgentSettings {
  final String providerName;
  final String baseUrl;
  final String apiKey;
  final String model;
  final double temperature;
  final bool toolsEnabled;
  final bool autoFallbackWithoutTools;
  final bool streamResponses;
  final String personaId;
  final String customSystemPrompt;
  final bool darkMode;

  /// عنوان خادم Piston مخصص لتشغيل الكود؛ فارغ يعني الخدمة المدمجة Wandbox.
  final String codeRunnerUrl;

  const AgentSettings({
    this.providerName = 'Kilo Gateway',
    this.baseUrl = 'https://ai-gateway.kilo.ai/api/v1',
    this.apiKey = '',
    this.model = 'z-ai/glm-5.4',
    this.temperature = 0.7,
    this.toolsEnabled = true,
    this.autoFallbackWithoutTools = true,
    this.streamResponses = true,
    this.personaId = 'coder',
    this.customSystemPrompt = '',
    this.darkMode = false,
    this.codeRunnerUrl = '',
  });

  bool get isConfigured =>
      apiKey.trim().isNotEmpty &&
      baseUrl.trim().isNotEmpty &&
      model.trim().isNotEmpty;

  AgentPersona get activePersona => AgentPersonas.byId(personaId);

  AgentSettings copyWith({
    String? providerName,
    String? baseUrl,
    String? apiKey,
    String? model,
    double? temperature,
    bool? toolsEnabled,
    bool? autoFallbackWithoutTools,
    bool? streamResponses,
    String? personaId,
    String? customSystemPrompt,
    bool? darkMode,
    String? codeRunnerUrl,
  }) {
    return AgentSettings(
      providerName: providerName ?? this.providerName,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      temperature: temperature ?? this.temperature,
      toolsEnabled: toolsEnabled ?? this.toolsEnabled,
      autoFallbackWithoutTools:
          autoFallbackWithoutTools ?? this.autoFallbackWithoutTools,
      streamResponses: streamResponses ?? this.streamResponses,
      personaId: personaId ?? this.personaId,
      customSystemPrompt: customSystemPrompt ?? this.customSystemPrompt,
      darkMode: darkMode ?? this.darkMode,
      codeRunnerUrl: codeRunnerUrl ?? this.codeRunnerUrl,
    );
  }

  Map<String, dynamic> toJson() => {
        'providerName': providerName,
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'model': model,
        'temperature': temperature,
        'toolsEnabled': toolsEnabled,
        'autoFallbackWithoutTools': autoFallbackWithoutTools,
        'streamResponses': streamResponses,
        'personaId': personaId,
        'customSystemPrompt': customSystemPrompt,
        'darkMode': darkMode,
        'codeRunnerUrl': codeRunnerUrl,
      };

  factory AgentSettings.fromJson(Map<String, dynamic> json) {
    return AgentSettings(
      providerName: json['providerName'] as String? ?? 'Kilo Gateway',
      baseUrl: json['baseUrl'] as String? ??
          'https://ai-gateway.kilo.ai/api/v1',
      apiKey: json['apiKey'] as String? ?? '',
      model: json['model'] as String? ?? 'z-ai/glm-5.4',
      temperature: (json['temperature'] as num?)?.toDouble() ?? 0.7,
      toolsEnabled: json['toolsEnabled'] as bool? ?? true,
      autoFallbackWithoutTools:
          json['autoFallbackWithoutTools'] as bool? ?? true,
      streamResponses: json['streamResponses'] as bool? ?? true,
      personaId: json['personaId'] as String? ?? 'coder',
      customSystemPrompt: json['customSystemPrompt'] as String? ?? '',
      darkMode: json['darkMode'] as bool? ?? false,
      codeRunnerUrl: json['codeRunnerUrl'] as String? ?? '',
    );
  }
}

/// يحوّل جلسة محادثة إلى نص منسق جاهز للمشاركة أو الحفظ.
String formatSessionForExport(ChatSession session) {
  final persona = AgentPersonas.byId(session.personaId);
  final date =
      '${session.updatedAt.year}/${session.updatedAt.month.toString().padLeft(2, '0')}/${session.updatedAt.day.toString().padLeft(2, '0')}';

  final buffer = StringBuffer()
    ..writeln('محادثة من تطبيق وكيل الذكاء')
    ..writeln('العنوان: ${session.title}')
    ..writeln('شخصية الوكيل: ${persona.name}')
    ..writeln('تاريخ آخر تحديث: $date')
    ..writeln('عدد الرسائل: ${session.messages.length}')
    ..writeln('--------------------------------')
    ..writeln();

  for (final msg in session.messages) {
    final isUser = msg.role == MessageRole.user;
    final hour = msg.timestamp.hour % 12 == 0 ? 12 : msg.timestamp.hour % 12;
    final minute = msg.timestamp.minute.toString().padLeft(2, '0');
    final period = msg.timestamp.hour >= 12 ? 'م' : 'ص';
    buffer.writeln('[${isUser ? 'أنا' : 'الوكيل'} | $hour:$minute $period]');
    if (msg.errorText != null) {
      buffer.writeln('خطأ: ${msg.errorText}');
    } else if (msg.content.trim().isEmpty) {
      buffer.writeln('(بدون نص)');
    } else {
      buffer.writeln(msg.content);
    }
    if (msg.toolCalls.isNotEmpty) {
      final titles = msg.toolCalls.map((t) => t.title).join('، ');
      buffer.writeln('(أدوات مستخدمة: $titles)');
    }
    buffer.writeln();
  }

  return buffer.toString().trim();
}
