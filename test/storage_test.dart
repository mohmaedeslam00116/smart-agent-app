import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smart_agent_app/models.dart';
import 'package:smart_agent_app/storage.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AgentStorage', () {
    test('يعيد الإعدادات الافتراضية عند فراغ المخزن', () async {
      final storage = AgentStorage();
      final settings = await storage.loadSettings();
      expect(settings.providerName, 'Kilo Gateway');
      expect(settings.baseUrl, 'https://ai-gateway.kilo.ai/api/v1');
      expect(settings.model, 'z-ai/glm-5.4');
      expect(settings.streamResponses, isTrue);
      expect(settings.isConfigured, isFalse);
    });

    test('حفظ وتحميل الإعدادات', () async {
      final storage = AgentStorage();
      const settings = AgentSettings(
        apiKey: 'key-123',
        model: 'my-model',
        streamResponses: false,
        darkMode: true,
      );
      await storage.saveSettings(settings);
      final loaded = await storage.loadSettings();
      expect(loaded.apiKey, 'key-123');
      expect(loaded.model, 'my-model');
      expect(loaded.streamResponses, isFalse);
      expect(loaded.darkMode, isTrue);
    });

    test('حفظ وتحميل الجلسات مع رسائلها', () async {
      final storage = AgentStorage();
      final session = ChatSession(
        id: 'sid',
        title: 'عنوان',
        personaId: 'editor',
        updatedAt: DateTime(2026, 5, 5),
        messages: [
          ChatMessage(
            id: 'm1',
            role: MessageRole.user,
            content: 'سلام',
            timestamp: DateTime(2026, 5, 5),
          ),
        ],
      );
      await storage.saveSessions([session]);
      final loaded = await storage.loadSessions();
      expect(loaded.length, 1);
      expect(loaded.first.messages.first.content, 'سلام');
    });

    test('عدد الجلسات المحفوظة يقتصر على 40', () async {
      final storage = AgentStorage();
      final sessions = List.generate(
        45,
        (i) => ChatSession(
          id: 's$i',
          title: 'جلسة $i',
          personaId: 'general',
          updatedAt: DateTime(2026),
        ),
      );
      await storage.saveSessions(sessions);
      final loaded = await storage.loadSessions();
      expect(loaded.length, 40);
      expect(loaded.first.id, 's0');
    });

    test('البيانات التالفة تعيد حالة آمنة', () async {
      SharedPreferences.setMockInitialValues(const {
        'smart_agent_settings_v1': 'not json',
        'smart_agent_sessions_v1': '{{{',
        'smart_agent_notes_v1': '[broken',
        'smart_agent_code_v1': 'not-json',
      });
      final storage = AgentStorage();
      expect((await storage.loadSettings()).providerName, 'Kilo Gateway');
      expect(await storage.loadSessions(), isEmpty);
      expect(await storage.loadNotes(), isEmpty);
      expect(await storage.loadCodeSnippets(), isEmpty);
    });

    test('حفظ وتحميل الملاحظات', () async {
      final storage = AgentStorage();
      final note = AgentNote(
        id: 'n1',
        title: 'عنوان',
        content: 'محتوى',
        updatedAt: DateTime(2026, 6, 6),
        source: 'agent',
      );
      await storage.saveNotes([note]);
      final loaded = await storage.loadNotes();
      expect(loaded.length, 1);
      expect(loaded.first.source, 'agent');
    });

    test('حفظ وتحميل مقتطفات الأكواد', () async {
      final storage = AgentStorage();
      final snippet = CodeSnippet(
        id: 'c1',
        title: 'تحويل الحرارة',
        language: 'python',
        content: 'print(30 * 9 / 5 + 32)',
        updatedAt: DateTime(2026, 7, 7),
        source: 'chat',
      );
      await storage.saveCodeSnippets([snippet]);
      final loaded = await storage.loadCodeSnippets();
      expect(loaded.length, 1);
      expect(loaded.first.title, 'تحويل الحرارة');
      expect(loaded.first.language, 'python');
      expect(loaded.first.content, contains('30 * 9'));
    });

    test('عدد المقتطفات المحفوظة يقتصر على 150', () async {
      final storage = AgentStorage();
      final snippets = List.generate(
        160,
        (i) => CodeSnippet(
          id: 'c$i',
          title: 'كود $i',
          language: 'python',
          content: 'print($i)',
          updatedAt: DateTime(2026),
        ),
      );
      await storage.saveCodeSnippets(snippets);
      final loaded = await storage.loadCodeSnippets();
      expect(loaded.length, 150);
      expect(loaded.first.id, 'c0');
    });

    test('generateId ينتج معرفات فريدة', () {
      final ids = List.generate(100, (_) => AgentStorage.generateId()).toSet();
      expect(ids.length, 100);
    });
  });
}
