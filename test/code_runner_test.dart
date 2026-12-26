import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;

import 'package:smart_agent_app/code_runner.dart';

/// خادم Wandbox وهمي يخدم قائمة المترجمات وطلبات التنفيذ.
http.Client _wandboxMockClient({
  String compileResponse = '{"status":"0","program_output":"5\\n","program_error":"","compiler_error":""}',
}) {
  return http_testing.MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/list.json')) {
      return http.Response(
        jsonEncode([
          {
            'name': 'cpython-3.9.25',
            'language': 'Python',
          },
          {
            'name': 'cpython-3.13.18',
            'language': 'Python',
          },
          {
            'name': 'cpython-head',
            'language': 'Python',
          },
          {
            'name': 'cpython-2.7.18',
            'language': 'Python',
          },
          {
            'name': 'gcc-9.3.0',
            'language': 'C++',
          },
          {
            'name': 'gcc-13.2.0',
            'language': 'C++',
          },
          {
            'name': 'gcc-head',
            'language': 'C++',
          },
        ]),
        200,
      );
    }
    if (path.endsWith('/compile.json')) {
      return http.Response(compileResponse, 200);
    }
    return http.Response('not found', 404);
  });
}

void main() {
  setUp(() {
    CodeRunnerService.resetCacheForTesting();
  });

  group('normalizeLanguage', () {
    test('يحول الأسماء الشائعة والاختصارات إلى المعرف القياسي', () {
      expect(CodeRunnerService.normalizeLanguage('python'), 'python');
      expect(CodeRunnerService.normalizeLanguage('PY'), 'python');
      expect(CodeRunnerService.normalizeLanguage('py'), 'python');
      expect(CodeRunnerService.normalizeLanguage('python3'), 'python');
      expect(CodeRunnerService.normalizeLanguage(' js '), 'javascript');
      expect(CodeRunnerService.normalizeLanguage('nodejs'), 'javascript');
      expect(CodeRunnerService.normalizeLanguage('c++'), 'cplusplus');
      expect(CodeRunnerService.normalizeLanguage('cpp'), 'cplusplus');
      expect(CodeRunnerService.normalizeLanguage('c#'), 'csharp');
      expect(CodeRunnerService.normalizeLanguage('golang'), 'go');
      expect(CodeRunnerService.normalizeLanguage('sqlite3'), 'sql');
      expect(CodeRunnerService.normalizeLanguage('sh'), 'bash');
    });

    test('يرجع null للغات غير مدعومة', () {
      expect(CodeRunnerService.normalizeLanguage('kotlin'), isNull);
      expect(CodeRunnerService.normalizeLanguage('dart'), isNull);
      expect(CodeRunnerService.normalizeLanguage(''), isNull);
    });

    test('الكتالوج يغطي أكثر من 30 لغة مع أسماء عربية', () {
      expect(CodeRunnerService.languages.length, greaterThanOrEqualTo(30));
      for (final lang in CodeRunnerService.languages) {
        expect(lang.arabicName, isNotEmpty);
        expect(lang.wandboxLanguage, isNotEmpty);
      }
    });

    test('specFor يجد المواصفة بالمعرف القياسي', () {
      expect(CodeRunnerService.specFor('python')!.wandboxLanguage, 'Python');
      expect(CodeRunnerService.specFor('nonexistent'), isNull);
    });

    test('امتدادات الملفات سليمة', () {
      expect(CodeRunnerService.fileExtensionFor('python'), '.py');
      expect(CodeRunnerService.fileExtensionFor('cplusplus'), '.cpp');
      expect(CodeRunnerService.fileExtensionFor('unknown'), '.txt');
    });
  });

  group('التشغيل عبر Wandbox', () {
    test('يختار أحدث مترجم مستقر مطابق للبادئة المفضلة', () async {
      final service = CodeRunnerService(client: _wandboxMockClient());
      final result = await service.runCode(
        language: 'py',
        code: 'print(2+3)',
      );
      // يتجنب head و 2.7 ويختار أحدث إصدار cpython-3.
      expect(result.compiler, 'cpython-3.13.18');
      expect(result.backend, 'Wandbox');
      expect(result.language, 'python');
      expect(result.exitCode, 0);
      expect(result.stdout, contains('5'));
      expect(result.succeeded, isTrue);
    });

    test('يفضل البادئة العامة عند عدم وجود بادئة مخصصة', () async {
      final service = CodeRunnerService(client: _wandboxMockClient());
      final result = await service.runCode(
        language: 'c++',
        code: 'int main(){}',
      );
      expect(result.compiler, 'gcc-13.2.0');
    });

    test('يفصل stdout عن stderr ويعرض رمز الخروج', () async {
      final service = CodeRunnerService(
        client: _wandboxMockClient(
          compileResponse:
              '{"status":"1","program_output":"out\\n","program_error":"err\\n","compiler_error":""}',
        ),
      );
      final result = await service.runCode(
        language: 'python',
        code: 'raise SystemExit(1)',
      );
      expect(result.exitCode, 1);
      expect(result.stdout, 'out\n');
      expect(result.stderr, 'err\n');
      expect(result.succeeded, isFalse);
      expect(result.statusLabel, contains('1'));
    });

    test('خطأ الترجمة يظهر في compileError', () async {
      final service = CodeRunnerService(
        client: _wandboxMockClient(
          compileResponse:
              '{"status":"1","program_output":"","program_error":"","compiler_error":"SyntaxError: invalid syntax"}',
        ),
      );
      final result = await service.runCode(
        language: 'python',
        code: 'print(2+',
      );
      expect(result.hasCompileError, isTrue);
      expect(result.compileError, contains('SyntaxError'));
      expect(result.statusLabel, contains('الترجمة'));
      final toolJson = result.toToolJson();
      expect(toolJson['status'], 'compile_error');
      expect(toolJson['compile_error'], contains('SyntaxError'));
    });

    test('اللغة غير المدعومة ترمي استثناء عربياً', () async {
      final service = CodeRunnerService(client: _wandboxMockClient());
      expect(
        () => service.runCode(language: 'dart', code: 'void main(){}'),
        throwsA(
          isA<CodeRunnerException>().having(
            (e) => e.message,
            'message',
            contains('غير مدعومة'),
          ),
        ),
      );
    });

    test('الكود الفارغ يرفض قبل الاتصال بالخدمة', () async {
      final service = CodeRunnerService(client: _wandboxMockClient());
      expect(
        () => service.runCode(language: 'python', code: '   '),
        throwsA(isA<CodeRunnerException>()),
      );
    });

    test('المخرجات الطويلة تقتصر في ناتج الأداة للنموذج', () async {
      final longOutput = 'x' * 5000;
      final service = CodeRunnerService(
        client: _wandboxMockClient(
          compileResponse:
              '{"status":"0","program_output":"$longOutput","program_error":"","compiler_error":""}',
        ),
      );
      final result = await service.runCode(
        language: 'python',
        code: 'print("...")',
      );
      final toolJson = result.toToolJson();
      expect(
        (toolJson['stdout'] as String).length,
        lessThanOrEqualTo(3300),
      );
      expect(toolJson['stdout'].toString(), contains('اقتصاص'));
    });

    test('المدخلات stdin تمرر في جسم الطلب', () async {
      String? capturedBody;
      final client = http_testing.MockClient((request) async {
        if (request.url.path.endsWith('/list.json')) {
          return http.Response(
            jsonEncode([
              {'name': 'cpython-3.13.18', 'language': 'Python'},
            ]),
            200,
          );
        }
        capturedBody = request.body;
        return http.Response(
          '{"status":"0","program_output":"hello Ahmed\\n","program_error":"","compiler_error":""}',
          200,
        );
      });
      final service = CodeRunnerService(client: client);
      await service.runCode(
        language: 'python',
        code: 'name=input()',
        stdin: 'Ahmed',
      );
      expect(capturedBody, isNotNull);
      final decoded = jsonDecode(capturedBody!) as Map<String, dynamic>;
      expect(decoded['stdin'], 'Ahmed');
      expect(decoded['compiler'], 'cpython-3.13.18');
    });
  });

  group('التشغيل عبر خادم Piston مخصص', () {
    test('يحل اللغة من runtimes ثم ينفذ ويعيد المخرجات', () async {
      final client = http_testing.MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/runtimes')) {
          return http.Response(
            jsonEncode([
              {
                'language': 'python',
                'version': '3.10.0',
                'aliases': ['py'],
              },
              {
                'language': 'node-javascript',
                'version': '18.0.0',
                'aliases': ['node', 'javascript'],
              },
            ]),
            200,
          );
        }
        if (path.endsWith('/execute')) {
          return http.Response(
            jsonEncode({
              'run': {
                'stdout': '42\n',
                'stderr': '',
                'code': 0,
                'output': '42\n',
              },
              'compile': {'code': null, 'stdout': '', 'stderr': ''},
              'status': {'id': 0, 'description': 'ok'},
            }),
            200,
          );
        }
        return http.Response('not found', 404);
      });

      final service = CodeRunnerService(client: client);
      final result = await service.runCode(
        language: 'py',
        code: 'print(42)',
        customPistonUrl: 'http://localhost:2000/',
      );
      expect(result.backend, 'Piston');
      expect(result.compiler, contains('python'));
      expect(result.exitCode, 0);
      expect(result.stdout, '42\n');
      expect(result.succeeded, isTrue);
    });

    test('خطأ ترجمة Piston ينعكس في النتيجة', () async {
      final client = http_testing.MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/runtimes')) {
          return http.Response(
            jsonEncode([
              {'language': 'gcc-c++', 'version': '12.0.0', 'aliases': ['c++', 'cpp']},
            ]),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'run': {'stdout': '', 'stderr': '', 'code': 1},
            'compile': {'code': 1, 'stderr': 'expected ;'},
            'status': {'id': 5, 'description': 'compile error'},
          }),
          200,
        );
      });

      final service = CodeRunnerService(client: client);
      final result = await service.runCode(
        language: 'cpp',
        code: 'int main(){',
        customPistonUrl: 'http://localhost:2000',
      );
      expect(result.hasCompileError, isTrue);
      expect(result.compileError, contains('expected ;'));
      expect(result.toToolJson()['status'], 'compile_error');
    });
  });
}
