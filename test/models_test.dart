import 'package:flutter_test/flutter_test.dart';

import 'package:smart_agent_app/models.dart';

void main() {
  group('ToolExecution', () {
    test('toJson/fromJson يحافظ على كل الحقول', () {
      const exec = ToolExecution(
        id: 't1',
        name: 'calculate',
        title: 'الحاسبة الرياضية',
        argsSummary: 'expression: 2+2',
        status: ToolStatus.success,
        resultPreview: '{"result": "4"}',
      );
      final restored = ToolExecution.fromJson(exec.toJson());
      expect(restored.id, 't1');
      expect(restored.name, 'calculate');
      expect(restored.title, 'الحاسبة الرياضية');
      expect(restored.argsSummary, 'expression: 2+2');
      expect(restored.status, ToolStatus.success);
      expect(restored.resultPreview, '{"result": "4"}');
    });

    test('الحالة المحفوظة كـ running تتحول إلى error بعد إعادة التحميل', () {
      final restored = ToolExecution.fromJson(const {
        'id': 't2',
        'name': 'get_weather',
        'title': 'الطقس المباشر',
        'argsSummary': '',
        'status': 'running',
      });
      expect(restored.status, ToolStatus.error);
    });

    test('fromJson يتعامل مع الحقول الناقصة', () {
      final restored = ToolExecution.fromJson(const {});
      expect(restored.id, '');
      expect(restored.status, ToolStatus.success);
      expect(restored.resultPreview, isNull);
    });
  });

  group('ChatMessage', () {
    test('الذهاب والعودة يحافظان على المحتوى والأدوات والبيانات', () {
      final msg = ChatMessage(
        id: 'm1',
        role: MessageRole.assistant,
        content: 'رد تجريبي',
        timestamp: DateTime(2026, 1, 15, 10, 30),
        toolCalls: const [
          ToolExecution(
            id: 'tc1',
            name: 'calculate',
            title: 'الحاسبة الرياضية',
            argsSummary: 'x',
            status: ToolStatus.success,
          ),
        ],
        modelUsed: 'gpt-test',
        notice: 'ملاحظة',
      );
      final restored = ChatMessage.fromJson(msg.toJson());
      expect(restored.content, 'رد تجريبي');
      expect(restored.role, MessageRole.assistant);
      expect(restored.toolCalls.length, 1);
      expect(restored.toolCalls.first.name, 'calculate');
      expect(restored.modelUsed, 'gpt-test');
      expect(restored.notice, 'ملاحظة');
      expect(restored.timestamp, DateTime(2026, 1, 15, 10, 30));
    });

    test('fromJson يعيد القيم الافتراضية عند غياب الحقول', () {
      final restored = ChatMessage.fromJson(const {});
      expect(restored.role, MessageRole.assistant);
      expect(restored.content, '');
      expect(restored.toolCalls, isEmpty);
    });
  });

  group('ChatSession', () {
    test('الذهاب والعودة يحافظان على الرسائل والشخصية', () {
      final session = ChatSession(
        id: 's1',
        title: 'محادثة تجريبية',
        personaId: 'coder',
        updatedAt: DateTime(2026, 2, 1, 8, 5),
        messages: [
          ChatMessage(
            id: 'm1',
            role: MessageRole.user,
            content: 'مرحبا',
            timestamp: DateTime(2026, 2, 1, 8, 5),
          ),
        ],
      );
      final restored = ChatSession.fromJson(session.toJson());
      expect(restored.id, 's1');
      expect(restored.title, 'محادثة تجريبية');
      expect(restored.personaId, 'coder');
      expect(restored.messages.length, 1);
      expect(restored.messages.first.content, 'مرحبا');
    });
  });

  group('AgentNote', () {
    test('الذهاب والعودة يحافظان على المصدر', () {
      final note = AgentNote(
        id: 'n1',
        title: 'عنوان',
        content: 'محتوى',
        updatedAt: DateTime(2026, 3, 3),
        source: 'agent',
      );
      final restored = AgentNote.fromJson(note.toJson());
      expect(restored.title, 'عنوان');
      expect(restored.content, 'محتوى');
      expect(restored.source, 'agent');
    });
  });

  group('AgentSettings', () {
    test('القيم الافتراضية تجعل الوكيل البرمجي المزود الأساسي', () {
      const settings = AgentSettings();
      expect(settings.providerName, 'Kilo Gateway');
      expect(settings.baseUrl, 'https://ai-gateway.kilo.ai/api/v1');
      expect(settings.model, 'z-ai/glm-5.4');
      expect(settings.streamResponses, isTrue);
      expect(settings.toolsEnabled, isTrue);
      expect(settings.autoFallbackWithoutTools, isTrue);
      expect(settings.codeRunnerUrl, '');
      expect(settings.isConfigured, isFalse);
      expect(settings.activePersona.id, 'coder');
    });

    test('الإعدادات المحفوظة من مزود آخر تبقى كما هي بعد التحميل', () {
      final restored = AgentSettings.fromJson(const {
        'providerName': 'OpenAI',
        'baseUrl': 'https://api.openai.com/v1',
        'model': 'gpt-4o-mini',
      });
      expect(restored.providerName, 'OpenAI');
      expect(restored.model, 'gpt-4o-mini');
    });

    test('الإعدادات القديمة الخالية من خيار البث تعيد true', () {
      final restored = AgentSettings.fromJson(const {'apiKey': 'k'});
      expect(restored.streamResponses, isTrue);
    });

    test('copyWith يعدل الحقل المطلوب فقط', () {
      const settings = AgentSettings();
      final updated = settings.copyWith(streamResponses: false);
      expect(updated.streamResponses, isFalse);
      expect(updated.toolsEnabled, isTrue);
      expect(settings.streamResponses, isTrue); // الأصل لم يتغير
    });

    test('خادم تشغيل الكود المخصص يُحفظ ويُستعاد', () {
      const settings = AgentSettings();
      final updated =
          settings.copyWith(codeRunnerUrl: 'http://192.168.1.5:2000');
      expect(updated.codeRunnerUrl, 'http://192.168.1.5:2000');
      final restored = AgentSettings.fromJson(updated.toJson());
      expect(restored.codeRunnerUrl, 'http://192.168.1.5:2000');
      // الإعدادات القديمة الخالية من الحقل تعود فارغة
      final legacy = AgentSettings.fromJson(
        const {'codeRunnerUrl': null},
      );
      expect(legacy.codeRunnerUrl, '');
    });

    test('toJson يتضمن خيار البث', () {
      const settings = AgentSettings();
      expect(settings.toJson().containsKey('streamResponses'), isTrue);
    });
  });

  group('AgentPersonas', () {
    test('byId يجد الشخصية الصحيحة ويرجع للافتراضية عند الجهالة', () {
      expect(AgentPersonas.byId('editor').id, 'editor');
      expect(AgentPersonas.byId('شخصية غير موجودة').id, 'general');
      expect(AgentPersonas.all.length, 4);
    });

    test('شخصية الوكيل البرمجي الكامل موجودة وموجهة للتشغيل الحقيقي', () {
      final coder = AgentPersonas.byId('coder');
      expect(coder.name, 'وكيل برمجي كامل');
      expect(coder.systemPrompt, contains('run_code'));
      expect(coder.systemPrompt, contains('manage_code'));
      expect(coder.systemPrompt, contains('أعد التنفيذ'));
      // لا يدّعي أن الكود يعمل قبل تنفيذه فعلياً
      expect(coder.systemPrompt, contains('قبل تنفيذه'));
    });
  });

  group('CodeSnippet', () {
    test('الذهاب والعودة يحافظ على كل الحقول', () {
      final snippet = CodeSnippet(
        id: 'c1',
        title: 'دالة الترحيب',
        language: 'python',
        content: 'print(1)',
        source: 'agent',
        updatedAt: DateTime(2026, 9, 9, 8, 0),
      );
      final restored = CodeSnippet.fromJson(snippet.toJson());
      expect(restored.id, 'c1');
      expect(restored.title, 'دالة الترحيب');
      expect(restored.language, 'python');
      expect(restored.content, 'print(1)');
      expect(restored.source, 'agent');
      expect(restored.updatedAt, DateTime(2026, 9, 9, 8, 0));
    });

    test('fromJson يعيد قيماً آمنة عند نقص الحقول', () {
      final restored = CodeSnippet.fromJson(const {});
      expect(restored.title, 'بدون عنوان');
      expect(restored.language, 'text');
      expect(restored.content, '');
      expect(restored.source, 'user');
    });

    test('copyWith يعدل الحقل المطلوب فقط', () {
      final snippet = CodeSnippet(
        id: 'c1',
        title: 'عنوان',
        language: 'python',
        content: 'x',
        updatedAt: DateTime(2026),
      );
      final updated = snippet.copyWith(content: 'y', language: 'javascript');
      expect(updated.content, 'y');
      expect(updated.language, 'javascript');
      expect(updated.title, 'عنوان');
      expect(updated.id, 'c1');
    });
  });

  group('ProviderPresets', () {
    test('Kilo Gateway هو المزود الأول والافتراضي', () {
      expect(ProviderPresets.all.first.name, 'Kilo Gateway');
      expect(
        ProviderPresets.all.first.baseUrl,
        'https://ai-gateway.kilo.ai/api/v1',
      );
      expect(ProviderPresets.all.first.defaultModel, 'z-ai/glm-5.4');
      expect(ProviderPresets.all.first.hint, contains('kilo_pat_'));
    });

    test('قائمة نماذج Kilo الموصى بها تضم التوجيه التلقائي وGLM', () {
      final kilo = ProviderPresets.all.first;
      expect(kilo.models, contains('z-ai/glm-5.4'));
      expect(kilo.models, contains('kilo-auto/frontier'));
      expect(kilo.models, contains('kilo-auto/free'));
      expect(kilo.models, contains('anthropic/claude-opus-5.6'));
    });

    test('بقية المزودين بقوا متاحين بعد Kilo', () {
      final names = ProviderPresets.all.map((p) => p.name).toList();
      expect(names, containsAll(const ['OpenAI', 'OpenRouter', 'Groq', 'Gemini', 'DeepSeek', 'مخصص']));
      expect(names.first, 'Kilo Gateway');
    });

    test('النماذج الافتراضية للمزودين الجاهزين غير فارغة', () {
      // «مخصص» هو الوحيد الذي يُترك فيه الرابط والنموذج فارغين عمداً.
      final readyPresets = ProviderPresets.all
          .where((p) => p.name != 'مخصص')
          .toList();
      expect(readyPresets, isNotEmpty);
      for (final preset in readyPresets) {
        expect(preset.name, isNotEmpty);
        expect(preset.baseUrl, isNotEmpty);
        expect(preset.defaultModel, isNotEmpty);
      }
      final custom =
          ProviderPresets.all.firstWhere((p) => p.name == 'مخصص');
      expect(custom.baseUrl, isEmpty);
      expect(custom.defaultModel, isEmpty);
    });
  });

  group('formatSessionForExport', () {
    test('يشمل الترويسة والشخصية والرسائل والأدوات والأخطاء', () {
      final session = ChatSession(
        id: 's1',
        title: 'اختبار التصدير',
        personaId: 'researcher',
        updatedAt: DateTime(2026, 4, 10, 14, 9),
        messages: [
          ChatMessage(
            id: 'm1',
            role: MessageRole.user,
            content: 'ابحث عن أينشتاين',
            timestamp: DateTime(2026, 4, 10, 14, 9),
          ),
          ChatMessage(
            id: 'm2',
            role: MessageRole.assistant,
            content: 'ألبرت أينشتاين عالم فيزياء.',
            timestamp: DateTime(2026, 4, 10, 14, 10),
            toolCalls: const [
              ToolExecution(
                id: 'tc1',
                name: 'wikipedia_search',
                title: 'البحث في ويكيبيديا',
                argsSummary: 'query: أينشتاين',
                status: ToolStatus.success,
              ),
            ],
          ),
          ChatMessage(
            id: 'm3',
            role: MessageRole.assistant,
            content: '',
            timestamp: DateTime(2026, 4, 10, 14, 11),
            errorText: 'انقطع الاتصال',
          ),
        ],
      );

      final text = formatSessionForExport(session);
      expect(text, contains('اختبار التصدير'));
      expect(text, contains('باحث ومحلل'));
      expect(text, contains('[أنا'));
      expect(text, contains('[الوكيل'));
      expect(text, contains('ابحث عن أينشتاين'));
      expect(text, contains('ألبرت أينشتاين عالم فيزياء.'));
      expect(text, contains('البحث في ويكيبيديا'));
      expect(text, contains('خطأ: انقطع الاتصال'));
      expect(text, contains('عدد الرسائل: 3'));
    });

    test('الرسالة الفارغة تظهر العبارة البديلة', () {
      final session = ChatSession(
        id: 's2',
        title: 'بدون نص',
        personaId: 'general',
        updatedAt: DateTime(2026, 4, 10),
        messages: [
          ChatMessage(
            id: 'm1',
            role: MessageRole.assistant,
            content: '',
            timestamp: DateTime(2026, 4, 10),
          ),
        ],
      );
      expect(formatSessionForExport(session), contains('(بدون نص)'));
    });
  });
}
