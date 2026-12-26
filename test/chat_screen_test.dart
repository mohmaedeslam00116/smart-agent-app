import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_agent_app/agent_service.dart';
import 'package:smart_agent_app/chat_screen.dart';
import 'package:smart_agent_app/code_runner.dart';
import 'package:smart_agent_app/models.dart';
import 'package:smart_agent_app/storage.dart';

ChatSession emptySession() => ChatSession(
      id: 's1',
      title: 'محادثة جديدة',
      personaId: 'general',
      updatedAt: DateTime(2026, 8, 1),
    );

void main() {
  late AgentService agentService;
  late CodeRunnerService codeRunner;
  CodeSnippet? savedCodeSnippet;

  setUp(() {
    agentService = AgentService(storage: AgentStorage(), onNotesChanged: () {});
    codeRunner = CodeRunnerService();
    savedCodeSnippet = null;
  });

  Widget wrap(ChatScreen screen) => MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: screen,
        ),
      );

  ChatScreen buildScreen({
    AgentSettings settings = const AgentSettings(),
    List<ChatSession> sessions = const [],
    void Function(AgentSettings)? onSettings,
    void Function(List<ChatSession>)? onSessions,
    void Function(String id)? onSelect,
    void Function()? onOpenSettings,
  }) {
    return ChatScreen(
      settings: settings,
      sessions: sessions,
      activeSessionId: 's1',
      agentService: agentService,
      codeRunner: codeRunner,
      onSaveCode: (snippet) async => savedCodeSnippet = snippet,
      onUpdateSettings: (s) async => onSettings?.call(s),
      onUpdateSessions: (s) async => onSessions?.call(s),
      onSelectSession: (id) => onSelect?.call(id),
      onOpenSettings: () async => onOpenSettings?.call(),
    );
  }

  testWidgets('تعرض شاشة الترحيب وتنبيه المفتاح عند عدم التهيئة', (tester) async {
    await tester.pumpWidget(wrap(buildScreen(
      sessions: [emptySession()],
    )));

    expect(find.text('وكيل الذكاء'), findsOneWidget);
    expect(
      find.text('أضف مفتاح API من الإعدادات لتفعيل الوكيل الذكي.'),
      findsOneWidget,
    );
    expect(find.text('جرّب مهام حقيقية الآن:'), findsOneWidget);
    expect(find.text('اختر شخصية الوكيل:'), findsOneWidget);
  });

  testWidgets('الضغط على مهمة جاهزة دون مفتاح يفتح الإعدادات', (tester) async {
    var settingsOpened = 0;
    await tester.pumpWidget(wrap(buildScreen(
      sessions: [emptySession()],
      onOpenSettings: () => settingsOpened++,
    )));

    await tester.scrollUntilVisible(
      find.text('ما حالة الطقس اليوم في الرياض؟'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ما حالة الطقس اليوم في الرياض؟'));
    await tester.pumpAndSettle();

    expect(
      find.text('أضف مفتاح API في الإعدادات أولاً لبدء المحادثة.'),
      findsOneWidget,
    );
    expect(settingsOpened, 1);
  });

  testWidgets('زر محادثة جديدة يستدعي التحديث بجلسة إضافية', (tester) async {
    List<ChatSession>? captured;
    String? selectedId;
    await tester.pumpWidget(wrap(buildScreen(
      sessions: [emptySession()],
      onSessions: (sessions) => captured = sessions,
      onSelect: (id) => selectedId = id,
    )));

    await tester.tap(find.byTooltip('محادثة جديدة'));
    await tester.pumpAndSettle();

    expect(captured, isNotNull);
    expect(captured!.length, 2);
    expect(captured!.first.id, isNot('s1'));
    expect(captured!.first.title, 'محادثة جديدة');
    expect(selectedId, captured!.first.id);
  });

  testWidgets('زر التصدير لجلسة فارغة يظهر رسالة إرشادية', (tester) async {
    await tester.pumpWidget(wrap(buildScreen(
      sessions: [emptySession()],
    )));

    await tester.tap(find.byTooltip('تصدير المحادثة'));
    await tester.pumpAndSettle();

    expect(
      find.text('لا توجد رسائل لتصديرها في هذه المحادثة بعد.'),
      findsOneWidget,
    );
  });

  testWidgets('تعرض الرسائل المحفوظة في فقاعات مع أزرار النسخ', (tester) async {
    final session = ChatSession(
      id: 's1',
      title: 'محادثة',
      personaId: 'general',
      updatedAt: DateTime(2026, 8, 1),
      messages: [
        ChatMessage(
          id: 'm1',
          role: MessageRole.user,
          content: 'سؤال المستخدم هنا',
          timestamp: DateTime(2026, 8, 1, 9, 0),
        ),
        ChatMessage(
          id: 'm2',
          role: MessageRole.assistant,
          content: 'رد الوكيل هنا',
          timestamp: DateTime(2026, 8, 1, 9, 1),
          toolCalls: const [
            ToolExecution(
              id: 'tc1',
              name: 'get_weather',
              title: 'الطقس المباشر',
              argsSummary: 'city: الرياض',
              status: ToolStatus.success,
              resultPreview: '{"temperature_c": 31}',
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(wrap(buildScreen(
      sessions: [session],
    )));

    expect(find.text('سؤال المستخدم هنا'), findsOneWidget);
    expect(find.text('رد الوكيل هنا'), findsOneWidget);
    expect(find.text('الطقس المباشر'), findsOneWidget);
    expect(find.byTooltip('نسخ الرد'), findsNWidgets(2));
    expect(find.byTooltip('إعادة التوليد'), findsOneWidget);
  });

  testWidgets('كتلة الكود في الرد تعرض أزرار التشغيل والحفظ والنسخ مع التلوين', (tester) async {
    final session = ChatSession(
      id: 's1',
      title: 'محادثة',
      personaId: 'coder',
      updatedAt: DateTime(2026, 8, 1),
      messages: [
        ChatMessage(
          id: 'm1',
          role: MessageRole.user,
          content: 'اكتب لي برنامج جمع',
          timestamp: DateTime(2026, 8, 1, 9, 0),
        ),
        ChatMessage(
          id: 'm2',
          role: MessageRole.assistant,
          content: 'إليك الكود:\n```python\nprint(2 + 3)\n```\nتم التنفيذ بنجاح.',
          timestamp: DateTime(2026, 8, 1, 9, 1),
        ),
      ],
    );

    await tester.pumpWidget(wrap(buildScreen(sessions: [session])));

    expect(find.text('python'), findsOneWidget);
    expect(find.text('نسخ'), findsOneWidget);
    expect(find.text('تشغيل'), findsOneWidget);
    expect(find.text('حفظ'), findsOneWidget);

    // حفظ الكتلة في مكتبة الأكواد عبر مربع حوار العنوان.
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    final dialogField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(dialogField, 'دالة الجمع');
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    await tester.pumpAndSettle();

    expect(savedCodeSnippet, isNotNull);
    expect(savedCodeSnippet!.title, 'دالة الجمع');
    expect(savedCodeSnippet!.language, 'python');
    expect(savedCodeSnippet!.content, 'print(2 + 3)');
    expect(savedCodeSnippet!.source, 'chat');
  });

  testWidgets('قائمة الجلسات الجانبية تعرض الجلسات المتاحة', (tester) async {
    final second = ChatSession(
      id: 's2',
      title: 'محادثة ثانية',
      personaId: 'editor',
      updatedAt: DateTime(2026, 8, 2),
      messages: List.generate(
        3,
        (i) => ChatMessage(
          id: 'm$i',
          role: MessageRole.user,
          content: 'رسالة $i',
          timestamp: DateTime(2026, 8, 2),
        ),
      ),
    );

    await tester.pumpWidget(wrap(buildScreen(
      sessions: [emptySession(), second],
    )));

    await tester.tap(find.byIcon(Icons.menu)); // زر القائمة الجانبية
    await tester.pumpAndSettle();

    expect(find.text('سجل المحادثات'), findsOneWidget);
    expect(find.text('محادثة ثانية'), findsOneWidget);
    expect(find.text('3 رسائل • 2026/08/02'), findsOneWidget);
  });
}
