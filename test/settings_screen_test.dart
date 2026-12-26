import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_agent_app/agent_service.dart';
import 'package:smart_agent_app/models.dart';
import 'package:smart_agent_app/settings_screen.dart';
import 'package:smart_agent_app/storage.dart';

void main() {
  late AgentService agentService;

  setUp(() {
    agentService = AgentService(
      storage: AgentStorage(),
      onNotesChanged: () {},
    );
  });

  /// يفتح شاشة الإعدادات فوق صفحة رئيسية حتى يعمل زر الرجوع بأمان.
  Future<void> openSettings(WidgetTester tester, SettingsScreen screen) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => screen),
              ),
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
  }

  /// يمرر قائمة الإعدادات رأسياً حتى يظهر العنصر المطلوب.
  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('تعرض قائمة المزودين والشخصيات', (tester) async {
    await openSettings(
      tester,
      SettingsScreen(
        initialSettings: const AgentSettings(),
        agentService: agentService,
        onSave: (_) async {},
      ),
    );

    expect(find.text('OpenAI'), findsOneWidget);
    expect(find.text('Groq'), findsOneWidget);
    expect(find.text('مزود الذكاء الاصطناعي'), findsOneWidget);

    await scrollTo(tester, find.text('وكيل ذكي شامل'));
    expect(find.text('وكيل ذكي شامل'), findsOneWidget);
    await scrollTo(tester, find.text('محرر كتابة محترف'));
    expect(find.text('محرر كتابة محترف'), findsOneWidget);
  });

  testWidgets('الحفظ يعيد الشخصية الجديدة وخيار البث المعدل', (tester) async {
    AgentSettings? saved;
    await openSettings(
      tester,
      SettingsScreen(
        initialSettings: const AgentSettings(),
        agentService: agentService,
        onSave: (s) async => saved = s,
      ),
    );

    await scrollTo(tester, find.text('وكيل برمجي كامل'));
    await tester.tap(find.text('وكيل برمجي كامل'));
    await tester.pumpAndSettle();

    await scrollTo(tester, find.text('بث الرد مباشرة أثناء التوليد'));
    await tester.tap(find.text('بث الرد مباشرة أثناء التوليد'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.personaId, 'coder');
    expect(saved!.streamResponses, isFalse);
    expect(saved!.toolsEnabled, isTrue);
  });

  testWidgets('اختيار مزود يملأ الرابط والنموذج الافتراضيين', (tester) async {
    AgentSettings? saved;
    await openSettings(
      tester,
      SettingsScreen(
        initialSettings: const AgentSettings(),
        agentService: agentService,
        onSave: (s) async => saved = s,
      ),
    );

    await tester.tap(find.text('DeepSeek'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.providerName, 'DeepSeek');
    expect(saved!.baseUrl, 'https://api.deepseek.com/v1');
    expect(saved!.model, 'deepseek-chat');
  });

  testWidgets('الحفظ برابط فارغ يظهر رسالة التحقق', (tester) async {
    await openSettings(
      tester,
      SettingsScreen(
        initialSettings: const AgentSettings(baseUrl: '', model: ''),
        agentService: agentService,
        onSave: (_) async {},
      ),
    );

    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    await tester.pumpAndSettle();

    await scrollTo(
      tester,
      find.text('يجب إدخال رابط الـ Base URL واسم النموذج.'),
    );
    expect(
      find.text('يجب إدخال رابط الـ Base URL واسم النموذج.'),
      findsOneWidget,
    );
  });
}
