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
          'أنت وكيل ذكاء اصطناعي عربي متطور يعمل على الهاتف. تساعد المستخدم في البحث، والتحليل، والحسابات، والطقس، والعملات، وتنظيم الملاحظات. استخدم الأدوات المتاحة لك تلقائياً للحصول على معلومات دقيقة وحديثة بدلاً من التخمين، ثم قدّم إجابة واضحة ومباشرة ومنظمة.',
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
      name: 'مساعد برمجي وتقني',
      shortDesc: 'كتابة الكود وحل الأخطاء التقنية',
      icon: Icons.code,
      systemPrompt:
          'أنت مهندس برمجيات خبير. قدّم حلولاً تقنية دقيقة، وأكواداً نظيفة ومختصرة مع شرح عملي مباشر، وحدّد أسباب الأخطاء وخطوات إصلاحها بوضوح.',
    ),
    AgentPersona(
      id: 'researcher',
      name: 'باحث ومحلل',
      shortDesc: 'بحث موسوعي ومقارنات منطقية',
      icon: Icons.menu_book,
      systemPrompt:
          'أنت باحث ومحلل معرفي دقيق. اعتمد على أداة ويكيبيديا والأدوات الحية للتحقق من الحقائق قبل الإجابة، وقدّم مقارنات متوازنة بين الإبداع والمنطق مع نقاط واضحة ومصادر عند توفرها.',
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

  const ProviderPreset({
    required this.name,
    required this.baseUrl,
    required this.defaultModel,
    required this.hint,
  });
}

class ProviderPresets {
  static const List<ProviderPreset> all = [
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
  final String personaId;
  final String customSystemPrompt;
  final bool darkMode;

  const AgentSettings({
    this.providerName = 'OpenAI',
    this.baseUrl = 'https://api.openai.com/v1',
    this.apiKey = '',
    this.model = 'gpt-4o-mini',
    this.temperature = 0.7,
    this.toolsEnabled = true,
    this.autoFallbackWithoutTools = true,
    this.personaId = 'general',
    this.customSystemPrompt = '',
    this.darkMode = false,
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
    String? personaId,
    String? customSystemPrompt,
    bool? darkMode,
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
      personaId: personaId ?? this.personaId,
      customSystemPrompt: customSystemPrompt ?? this.customSystemPrompt,
      darkMode: darkMode ?? this.darkMode,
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
        'personaId': personaId,
        'customSystemPrompt': customSystemPrompt,
        'darkMode': darkMode,
      };

  factory AgentSettings.fromJson(Map<String, dynamic> json) {
    return AgentSettings(
      providerName: json['providerName'] as String? ?? 'OpenAI',
      baseUrl: json['baseUrl'] as String? ?? 'https://api.openai.com/v1',
      apiKey: json['apiKey'] as String? ?? '',
      model: json['model'] as String? ?? 'gpt-4o-mini',
      temperature: (json['temperature'] as num?)?.toDouble() ?? 0.7,
      toolsEnabled: json['toolsEnabled'] as bool? ?? true,
      autoFallbackWithoutTools:
          json['autoFallbackWithoutTools'] as bool? ?? true,
      personaId: json['personaId'] as String? ?? 'general',
      customSystemPrompt: json['customSystemPrompt'] as String? ?? '',
      darkMode: json['darkMode'] as bool? ?? false,
    );
  }
}
