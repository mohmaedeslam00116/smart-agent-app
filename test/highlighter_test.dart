import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_agent_app/highlighter.dart';

void main() {
  group('CodeHighlighter', () {
    test('يفكك الكود مع الحفاظ على النص كاملاً', () {
      const code = 'def add(a, b):\n    return a + b  # جمع\n';
      final spans = CodeHighlighter.highlight(code, 'python');
      final joined = spans.map((s) => s.text ?? '').join();
      expect(joined, code);
    });

    test('يلون الكلمات المفتاحية بلون الكلمات المفتاحية', () {
      final spans = CodeHighlighter.highlight('if x:', 'python');
      final kw = spans.firstWhere(
        (s) => s.text == 'if',
      );
      expect(kw.style?.color, const Color(0xFFFF7B72));
    });

    test('يلون النصوص بين علامات الاقتباس', () {
      final spans = CodeHighlighter.highlight('name = "hello"', 'python');
      final str = spans.firstWhere((s) => s.text == '"hello"');
      expect(str.style?.color, const Color(0xFFA5D6FF));
    });

    test('يلون التعليقات بلون التعليقات حسب اللغة', () {
      // تعليق بايثون بـ #
      final pySpans = CodeHighlighter.highlight('x = 1 # ملاحظة', 'python');
      final pyComment = pySpans.firstWhere((s) => (s.text ?? '').startsWith('#'));
      expect(pyComment.style?.color, const Color(0xFF8B949E));

      // تعليق جافاسكربت بـ //
      final jsSpans = CodeHighlighter.highlight('let a = 1; // note', 'js');
      final jsComment = jsSpans.firstWhere((s) => (s.text ?? '').startsWith('//'));
      expect(jsComment.style?.color, const Color(0xFF8B949E));
    });

    test('يلون الأرقام والدوال', () {
      final spans = CodeHighlighter.highlight('print(3.14)', 'python');
      final num = spans.firstWhere((s) => s.text == '3.14');
      expect(num.style?.color, const Color(0xFF79C0FF));
      final fn = spans.firstWhere((s) => s.text == 'print');
      expect(fn.style?.color, const Color(0xFFD2A8FF));
    });

    test('اللغة غير المعروفة تعامل كنص عادي دون تعليقات مفترضة', () {
      final spans = CodeHighlighter.highlight('# ليس تعليقاً هنا', 'text');
      final plain = spans.firstWhere((s) => (s.text ?? '').contains('#'));
      // لا يطبق لون التعليقات على نص غير معروف اللغة
      expect(plain.style?.color, isNot(const Color(0xFF8B949E)));
    });

    test('كود فارغ يعيد قائمة سليمة', () {
      final spans = CodeHighlighter.highlight('', 'python');
      expect(spans, isEmpty);
    });

    test('النص العربي داخل الكود لا يكسر التفكيك', () {
      const code = 'print("مرحبا بالعالم")';
      final spans = CodeHighlighter.highlight(code, 'python');
      final joined = spans.map((s) => s.text ?? '').join();
      expect(joined, code);
    });
  });
}
