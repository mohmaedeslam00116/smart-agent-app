import 'package:flutter/material.dart';

import 'code_runner.dart';

/// مُلوِّن كود خفيف بدون حزم خارجية: يغطي التعليقات والنصوص والأرقام
/// والكلمات المفتاحية والدوال للغات الأكثر شيوعاً بأسلوب GitHub Dark.
class CodeHighlighter {
  // لوحة الألوان (GitHub Dark).
  static const Color _keywordColor = Color(0xFFFF7B72);
  static const Color _stringColor = Color(0xFFA5D6FF);
  static const Color _commentColor = Color(0xFF8B949E);
  static const Color _numberColor = Color(0xFF79C0FF);
  static const Color _functionColor = Color(0xFFD2A8FF);
  static const Color _builtinColor = Color(0xFFFFA657);
  static const Color _plainColor = Color(0xFFE6EDF3);

  /// الكلمات المفتاحية المشتركة بين معظم لغات البرمجة الشائعة.
  static const Set<String> _keywords = {
    'abstract', 'and', 'as', 'assert', 'async', 'await', 'break', 'case',
    'catch', 'chan', 'class', 'const', 'continue', 'crate', 'def', 'default',
    'defer', 'del', 'delete', 'do', 'elif', 'else', 'end', 'enum', 'except',
    'export', 'extends', 'external', 'final', 'finally', 'fn', 'for',
    'foreach', 'fun', 'function', 'global', 'go', 'if', 'impl',
    'implements', 'import', 'in', 'instanceof', 'interface', 'is',
    'lambda', 'let', 'lock', 'loop', 'match', 'mod', 'module', 'mut',
    'namespace', 'new', 'nonlocal', 'not', 'operator', 'or', 'out',
    'override', 'package', 'pass', 'params', 'private', 'protected',
    'pub', 'public', 'raise', 'ref', 'require', 'return', 'sealed',
    'select', 'self', 'static', 'struct', 'super', 'switch', 'sync',
    'template', 'this', 'throw', 'trait', 'try', 'type', 'typeof',
    'unsafe', 'use', 'using', 'var', 'virtual', 'when', 'where', 'while',
    'with', 'yield', 'unchecked', 'value',
  };

  /// الأنواع والدوال المدمجة الشائعة.
  static const Set<String> _builtins = {
    'Any', 'Array', 'Err', 'False', 'List', 'Map', 'Math', 'None', 'NaN',
    'NULL', 'nil', 'Object', 'Ok', 'Option', 'Result', 'Self', 'Some',
    'Set', 'String', 'System', 'True', 'Vec', 'any', 'array', 'bool',
    'boolean', 'byte', 'char', 'console', 'dict', 'double', 'dynamic',
    'echo', 'false', 'f32', 'f64', 'float', 'i8', 'i16', 'i32', 'i64',
    'input', 'int', 'int8', 'int16', 'int32', 'int64', 'isize', 'len',
    'list', 'long', 'main', 'null', 'number', 'object', 'print',
    'printf', 'println', 'range', 'set', 'short', 'str', 'string',
    'tuple', 'true', 'u8', 'u16', 'u32', 'u64', 'uint', 'uint8',
    'undefined', 'usize', 'void',
  };

  /// أساليب التعليقات لكل مجموعة لغات.
  static String _commentPatternFor(String canonicalLang) {
    switch (canonicalLang) {
      case 'python':
      case 'ruby':
      case 'bash':
      case 'perl':
      case 'r':
      case 'nim':
      case 'elixir':
      case 'julia':
      case 'crystal':
      case 'groovy':
      case 'lisp':
        return r'#[^\n]*';
      case 'sql':
      case 'lua':
      case 'haskell':
        return r'--[^\n]*';
      case 'text':
        return r'(?!)'; // نمط لا يطابق شيئاً أبداً.
      default:
        return r'//[^\n]*|/\*[\s\S]*?\*/';
    }
  }

  /// بدائل النصوص: "..." أو '...' أو `...` مع الهروبات.
  static final String _stringAlternation =
      r'"(?:\\.|[^"\\\n])*"' // "نص مزدوج"
      r"|'(?:\\.|[^'\\\n])*'" // 'نص مفرد'
      r'|`(?:\\.|[^`\\])*`'; // `نص عكسي`

  /// نمط النصوص والأرقام والمعرفات (تدمج مع نمط التعليقات لكل لغة).
  static final String _basePattern =
      '(?<str>__STRINGS__)|'
      r'(?<num>\b\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?\b)|'
      r'(?<id>[A-Za-z_$][A-Za-z0-9_$]*)';

  /// يبني قائمة TextSpan ملونة لعرض الكود داخل واجهة المحادثة.
  static List<TextSpan> highlight(String code, String rawLang) {
    if (code.isEmpty) return const [];
    final lang = CodeRunnerService.normalizeLanguage(rawLang) ?? 'text';
    final commentPattern = _commentPatternFor(lang);
    final pattern = RegExp(
      '(?<com>$commentPattern)|${_basePattern.replaceFirst('__STRINGS__', _stringAlternation)}',
      multiLine: true,
    );

    final spans = <TextSpan>[];
    var cursor = 0;

    for (final match in pattern.allMatches(code)) {
      if (match.start > cursor) {
        spans.add(_plain(code.substring(cursor, match.start)));
      }

      final comment = match.namedGroup('com');
      final str = match.namedGroup('str');
      final num = match.namedGroup('num');
      final id = match.namedGroup('id');

      if (comment != null) {
        spans.add(TextSpan(
          text: comment,
          style: const TextStyle(
            color: _commentColor,
            fontStyle: FontStyle.italic,
          ),
        ));
      } else if (str != null) {
        spans.add(TextSpan(
          text: str,
          style: const TextStyle(color: _stringColor),
        ));
      } else if (num != null) {
        spans.add(TextSpan(
          text: num,
          style: const TextStyle(color: _numberColor),
        ));
      } else if (id != null) {
        spans.add(_identifierSpan(code, id, match.end));
      }
      cursor = match.end;
    }

    if (cursor < code.length) {
      spans.add(_plain(code.substring(cursor)));
    }
    if (spans.isEmpty) {
      spans.add(_plain(code));
    }
    return spans;
  }

  static TextSpan _plain(String text) =>
      TextSpan(text: text, style: const TextStyle(color: _plainColor));

  static TextSpan _identifierSpan(String code, String id, int position) {
    if (_keywords.contains(id)) {
      return TextSpan(
        text: id,
        style: const TextStyle(color: _keywordColor),
      );
    }
    if (_isFunctionCall(code, position)) {
      return TextSpan(
        text: id,
        style: const TextStyle(color: _functionColor),
      );
    }
    if (_builtins.contains(id)) {
      return TextSpan(
        text: id,
        style: const TextStyle(color: _builtinColor),
      );
    }
    return _plain(id);
  }

  /// يتحقق مما إذا كان المعرف يتبعه قوس فتح (استدعاء دالة).
  static bool _isFunctionCall(String code, int position) {
    for (var i = position; i < code.length; i++) {
      final ch = code[i];
      if (ch == '(') return true;
      if (ch != ' ' && ch != '\t' && ch != '\n' && ch != '\r') return false;
    }
    return false;
  }
}
