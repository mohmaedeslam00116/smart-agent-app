import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_agent_app/models.dart';
import 'package:smart_agent_app/notes_screen.dart';

void main() {
  AgentNote testNote() => AgentNote(
        id: 'n1',
        title: 'ملاحظة أولى',
        content: 'محتوى تجريبي',
        updatedAt: DateTime(2026, 7, 1, 10, 30),
      );

  Widget wrap(NotesScreen screen) => MaterialApp(home: screen);

  testWidgets('تعرض الملاحظات مع شارة المصدر اليدوي', (tester) async {
    await tester.pumpWidget(wrap(NotesScreen(
      notes: [testNote()],
      onUpdateNotes: (_) async {},
    )));
    expect(find.text('ملاحظة أولى'), findsOneWidget);
    expect(find.text('يدوي'), findsOneWidget);
  });

  testWidgets('تعرض الحالة الفارغة عند غياب الملاحظات', (tester) async {
    await tester.pumpWidget(wrap(NotesScreen(
      notes: const [],
      onUpdateNotes: (_) async {},
    )));
    expect(find.text('لا توجد ملاحظات محفوظة بعد'), findsOneWidget);
  });

  testWidgets('إنشاء ملاحظة يستدعي التحديث بملاحظة جديدة', (tester) async {
    List<AgentNote>? captured;
    await tester.pumpWidget(wrap(NotesScreen(
      notes: const [],
      onUpdateNotes: (notes) async => captured = notes,
    )));

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    final dialogFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    expect(dialogFields, findsNWidgets(2));

    await tester.enterText(dialogFields.at(0), 'ملاحظة جديدة');
    await tester.enterText(dialogFields.at(1), 'نص المحتوى');
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    await tester.pumpAndSettle();

    expect(captured, isNotNull);
    expect(captured!.length, 1);
    expect(captured!.first.title, 'ملاحظة جديدة');
    expect(captured!.first.content, 'نص المحتوى');
    expect(captured!.first.source, 'user');
  });

  testWidgets('الحذف بعد التأكيد يستدعي التحديث بقائمة فارغة', (tester) async {
    List<AgentNote>? captured;
    await tester.pumpWidget(wrap(NotesScreen(
      notes: [testNote()],
      onUpdateNotes: (notes) async => captured = notes,
    )));

    await tester.tap(find.byTooltip('حذف'));
    await tester.pumpAndSettle();
    expect(find.text('هل تريد حذف "ملاحظة أولى"؟'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'حذف'));
    await tester.pumpAndSettle();

    expect(captured, isNotNull);
    expect(captured, isEmpty);
  });

  testWidgets('البحث يرشح الملاحظات المطابقة', (tester) async {
    final notes = [
      testNote(),
      AgentNote(
        id: 'n2',
        title: 'قائمة تسوق',
        content: 'حليب وخبز',
        updatedAt: DateTime(2026, 7, 2),
      ),
    ];
    await tester.pumpWidget(wrap(NotesScreen(
      notes: notes,
      onUpdateNotes: (_) async {},
    )));

    expect(find.text('قائمة تسوق'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'تسوق');
    await tester.pumpAndSettle();

    expect(find.text('ملاحظة أولى'), findsNothing);
    expect(find.text('قائمة تسوق'), findsOneWidget);
    expect(find.text('لا توجد نتائج مطابقة للبحث'), findsNothing);
  });

  testWidgets('البحث بلا نتائج يعرض رسالة مطابقة', (tester) async {
    await tester.pumpWidget(wrap(NotesScreen(
      notes: [testNote()],
      onUpdateNotes: (_) async {},
    )));

    await tester.enterText(find.byType(TextField).first, 'كلمة غير موجودة');
    await tester.pumpAndSettle();

    expect(find.text('لا توجد نتائج مطابقة للبحث'), findsOneWidget);
    expect(find.text('ملاحظة أولى'), findsNothing);
  });
}
