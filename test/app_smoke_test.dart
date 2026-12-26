import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smart_agent_app/main.dart';

void main() {
  testWidgets('التطبيق يقلع في تبويب المحادثة مع شريط التنقل', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const SmartAgentApp());
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('الوكيل'), findsWidgets);
    expect(find.text('الأكواد'), findsWidgets);
    expect(find.text('الملاحظات'), findsWidgets);
    // شاشة الترحيب ظاهرة لأن الإعدادات غير مهيأة
    expect(find.text('وكيل الذكاء'), findsOneWidget);
    expect(
      find.text('أضف مفتاح API من الإعدادات لتفعيل الوكيل الذكي.'),
      findsOneWidget,
    );
  });

  testWidgets('الانتقال لتبويب الأكواد يعرض الحالة الفارغة وزر التشغيل', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const SmartAgentApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('الأكواد').last);
    await tester.pumpAndSettle();

    expect(find.text('لا توجد أكواد محفوظة بعد'), findsOneWidget);
    expect(find.text('تشغيل كود'), findsOneWidget);
    expect(find.text('0 مقتطف محفوظ'), findsOneWidget);
  });

  testWidgets('الانتقال لتبويب الملاحظات يعرض الحالة الفارغة', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const SmartAgentApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('الملاحظات').last);
    await tester.pumpAndSettle();

    expect(find.text('لا توجد ملاحظات محفوظة بعد'), findsOneWidget);
    expect(find.byTooltip('نسخ'), findsNothing);
  });
}
