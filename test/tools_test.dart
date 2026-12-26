import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smart_agent_app/code_runner.dart';
import 'package:smart_agent_app/storage.dart';
import 'package:smart_agent_app/tools.dart';

void main() {
  late AgentToolRegistry registry;
  var notesChangedCalls = 0;
  var codeChangedCalls = 0;

  /// خدمة تشغيل وهمية تخدم قائمة Wandbox وطلب التنفيذ.
  http.Client stubRunnerClient({
    String stdoutText = '7\n',
    String stderrText = '',
    int status = 0,
  }) {
    return http_testing.MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/list.json')) {
        return http.Response(
          jsonEncode([
            {'name': 'cpython-3.13.18', 'language': 'Python'},
            {'name': 'gcc-13.2.0', 'language': 'C++'},
            {'name': 'nodejs-20.17.0', 'language': 'JavaScript'},
          ]),
          200,
        );
      }
      if (path.endsWith('/compile.json')) {
        return http.Response(
          jsonEncode({
            'status': '$status',
            'program_output': stdoutText,
            'program_error': stderrText,
            'compiler_error': '',
          }),
          200,
        );
      }
      return http.Response('not found', 404);
    });
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CodeRunnerService.resetCacheForTesting();
    notesChangedCalls = 0;
    codeChangedCalls = 0;
    registry = AgentToolRegistry(
      client: http.Client(),
      storage: AgentStorage(),
      onNotesChanged: () => notesChangedCalls++,
      codeRunner: CodeRunnerService(client: stubRunnerClient()),
      onCodeChanged: () => codeChangedCalls++,
    );
  });

  group('أداة الحاسبة', () {
    test('تراعي أولوية العمليات', () async {
      final result =
          await registry.execute('calculate', {'expression': '2+3*4'});
      expect(result['result'], '14');
    });

    test('تدعم الأقواس والجذور', () async {
      final result = await registry
          .execute('calculate', {'expression': '(1250 * 0.15) + sqrt(144)'});
      expect(result['result'], '199.5');
    });

    test('تدعم القوى', () async {
      final result =
          await registry.execute('calculate', {'expression': '2^10'});
      expect(result['result'], '1024');
    });

    test('تحول الأرقام والرموز العربية', () async {
      final result =
          await registry.execute('calculate', {'expression': '٥ × ٣'});
      expect(result['result'], '15');
    });

    test('القسمة على صفر تعيد خطأ منسقاً', () async {
      final result =
          await registry.execute('calculate', {'expression': '10/0'});
      expect(result.containsKey('error'), isTrue);
      expect(result['error'].toString(), contains('قسمة على صفر'));
    });

    test('التعبير الفارغ يعيد رسالة خطأ', () async {
      final result = await registry.execute('calculate', {'expression': ''});
      expect(result['error'], 'التعبير الحسابي فارغ.');
    });

    test('الثوابت مثل pi تُحسب بدقة', () async {
      final result = await registry.execute('calculate', {'expression': 'pi'});
      expect(result['result'], '3.141593');
    });
  });

  group('أداة التاريخ والوقت', () {
    test('فرق التوقيت الصحيح يظهر في التسمية', () async {
      final result = await registry
          .execute('get_current_datetime', {'utc_offset_hours': 3});
      expect(result['timezone'], 'UTC+3');
      expect(result['date_iso'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(result['time_24h'], matches(RegExp(r'^\d{2}:\d{2}$')));
      expect(result['day_name'], isNotEmpty);
      expect(result['date_arabic'], contains(result['day_name']));
    });

    test('فرق التوقيت الكسري يظهر بمنزلة عشرية', () async {
      final result = await registry
          .execute('get_current_datetime', {'utc_offset_hours': 5.5});
      expect(result['timezone'], 'UTC+5.5');
    });
  });

  group('أداة تحليل النصوص', () {
    test('تحسب الكلمات والجمل ووقت القراءة', () async {
      const text = 'واحد اثنان ثلاثة. أربعة خمسة!';
      final result = await registry.execute('analyze_text', {'text': text});
      expect(result['words'], 5);
      expect(result['sentences'], 2);
      expect(result['characters'], text.length);
      expect(result['paragraphs'], 1);
      expect(result['estimated_reading_seconds'], greaterThanOrEqualTo(1));
      expect(result['top_words'], isNotEmpty);
    });

    test('النص الفارغ يعيد خطأ', () async {
      final result = await registry.execute('analyze_text', {'text': '   '});
      expect(result['error'], 'النص فارغ.');
    });
  });

  group('أداة البحث في الويب', () {
    const ddgResultsHtml = '''
<html><body>
<div class="result results_links web-result">
  <h2 class="result__title">
    <a rel="nofollow" class="result__a" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fexample.com%2Fai-news%26page%3D1&amp;rut=abc123">أخبار الذكاء الاصطناعي 2026</a>
  </h2>
  <a class="result__snippet" href="//duckduckgo.com/l/?uddg=x">ملخص شامل عن &quot;التطورات&quot; الأخيرة</a>
</div>
<div class="result results_links web-result">
  <h2 class="result__title">
    <a rel="nofollow" class="result__a" href="https://direct.example.org/docs">توثيق GLM الرسمي</a>
  </h2>
  <a class="result__snippet" href="https://direct.example.org/docs">كل ما تحتاج معرفته عن النماذج</a>
</div>
</body></html>''';

    AgentToolRegistry searchRegistry(int status, {String body = ''}) {
      return AgentToolRegistry(
        client: http_testing.MockClient((request) async {
          return http.Response.bytes(utf8.encode(body), status);
        }),
        storage: AgentStorage(),
        onNotesChanged: () {},
      );
    }

    test('تفكك روابط إعادة التوجيه وتستخرج العناوين والمقتطفات', () async {
      final reg = searchRegistry(200, body: ddgResultsHtml);
      final result = await reg.execute(
        'web_search',
        {'query': 'أخبار الذكاء الاصطناعي'},
      );
      expect(result['found'], isTrue);
      expect(result['engine'], 'DuckDuckGo');
      final results = result['results'] as List;
      expect(results.length, 2);
      expect(results.first['title'], 'أخبار الذكاء الاصطناعي 2026');
      expect(results.first['url'], 'https://example.com/ai-news&page=1');
      expect(results.first['snippet'], contains('التطورات'));
      expect(results.last['url'], 'https://direct.example.org/docs');
    });

    test('عبارة فارغة تعيد خطأ', () async {
      final reg = searchRegistry(200);
      final result = await reg.execute('web_search', {'query': '  '});
      expect(result['error'], 'يرجى توفير عبارة البحث.');
    });

    test('صفحة بلا نتائج تعيد found: false', () async {
      final reg = searchRegistry(200, body: '<html><body>لا شيء هنا</body></html>');
      final result = await reg.execute('web_search', {'query': 'شيء نادر'});
      expect(result['found'], isFalse);
      expect(result['message'], contains('لم يتم العثور على نتائج'));
    });

    test('فشل الخدمة يعيد خطأ منسقاً', () async {
      final reg = searchRegistry(503);
      final result = await reg.execute('web_search', {'query': 'اختبار'});
      expect(result['error'], contains('تعذر الاتصال بخدمة البحث'));
    });
  });

  group('أداة قراءة صفحة الويب', () {
    const articleHtml = '''
<html><head><title>مقال تجريبي</title>
<style>body { color: red; }</style>
<script>window.tracker = 1;</script></head>
<body>
<header>قائمة تنقل يجب إزالتها</header>
<article>
<h1>عنوان المقال</h1>
<p>هذه هي الفقرة الأولى &amp; تحتوي على &quot;نص&quot; مهم.</p>
<p>وهذه الفقرة الثانية.</p>
</article>
<footer>تذييل غير مهم</footer>
</body></html>''';

    test('تستخرج العنوان والنص وتزيل السكربت والتذييل', () async {
      final reg = AgentToolRegistry(
        client: http_testing.MockClient((request) async {
          expect(request.url.toString(), 'https://example.com/post/1');
          return http.Response.bytes(utf8.encode(articleHtml), 200);
        }),
        storage: AgentStorage(),
        onNotesChanged: () {},
      );
      final result = await reg
          .execute('read_webpage', {'url': 'example.com/post/1'});
      expect(result['title'], 'مقال تجريبي');
      expect(result['url'], 'https://example.com/post/1');
      expect(result['content'], contains('الفقرة الأولى'));
      expect(result['content'], contains('نص'));
      expect(result['content'], isNot(contains('window.tracker')));
      expect(result['content'], isNot(contains('قائمة تنقل')));
      expect(result['truncated'], isFalse);
    });

    test('رابط فارغ يعيد خطأ', () async {
      final reg = AgentToolRegistry(
        client: http_testing.MockClient(
          (request) async => http.Response.bytes(utf8.encode(''), 200),
        ),
        storage: AgentStorage(),
        onNotesChanged: () {},
      );
      final result = await reg.execute('read_webpage', {'url': ''});
      expect(result['error'], 'يرجى توفير رابط الصفحة.');
    });

    test('رمز حالة غير ناجح يعيد خطأ منسقاً', () async {
      final reg = AgentToolRegistry(
        client: http_testing.MockClient(
          (request) async =>
              http.Response.bytes(utf8.encode('Not Found'), 404),
        ),
        storage: AgentStorage(),
        onNotesChanged: () {},
      );
      final result = await reg
          .execute('read_webpage', {'url': 'https://example.com/missing'});
      expect(result['error'], contains('تعذر فتح الصفحة (رمز 404)'));
    });

    test('النص الطويل يُقص عند الحد الأقصى', () {
      final longHtml = '<html><head><title>طويل</title></head><body>'
          '<p>${'كلمة ' * 3000}</p></body></html>';
      final extracted = AgentToolRegistry.extractWebpageText(
        longHtml,
        'https://example.com/long',
      );
      expect(extracted['truncated'], isTrue);
      expect((extracted['content'] as String).length, 4000);
    });
  });

  group('مساعدات تحليل HTML', () {
    test('decodeHtmlEntities يفك الترميزات الشائعة والرقمية', () {
      expect(
        AgentToolRegistry.decodeHtmlEntities('a&amp;b &lt;c&gt; &#39;d&#39; &quot;e&quot;'),
        "a&b <c> 'd' \"e\"",
      );
      expect(AgentToolRegistry.decodeHtmlEntities('&#1605;رء'), 'مرء');
    });

    test('stripHtmlTags يزيل الوسوم ويبقي النص', () {
      expect(
        AgentToolRegistry.stripHtmlTags('<b>نص</b> <i>آخر</i>'),
        'نص آخر',
      );
    });
  });

  group('التحقق من المدخلات دون اتصال بالشبكة', () {
    test('بحث ويكيبيديا بلا عبارة يعيد خطأ', () async {
      final result =
          await registry.execute('wikipedia_search', {'query': ''});
      expect(result['error'], 'يرجى توفير عبارة البحث.');
    });

    test('الطقس بلا مدينة يعيد خطأ', () async {
      final result = await registry.execute('get_weather', {'city': ''});
      expect(result['error'], 'يرجى تحديد اسم المدينة.');
    });

    test('تحويل العملة بمبلغ مفقود يعيد خطأ', () async {
      final result = await registry
          .execute('convert_currency', {'from': 'USD', 'to': 'SAR'});
      expect(result['error'], 'المبلغ غير صالح للتحويل.');
    });

    test('اسم أداة غير معروف يعيد خطأ', () async {
      final result = await registry.execute('nope', {});
      expect(result['error'], 'أداة غير معروفة: nope');
    });
  });

  group('أداة الملاحظات', () {
    test('دورة الحياة الكاملة: إنشاء، عرض، تحديث، حذف', () async {
      final created = await registry.execute('manage_notes', {
        'action': 'create',
        'title': 'مهمة اليوم',
        'content': 'إنهاء التقرير قبل الخامسة',
      });
      expect(created['status'], 'created');
      expect(created['title'], 'مهمة اليوم');
      expect(notesChangedCalls, 1);

      final listed =
          await registry.execute('manage_notes', {'action': 'list'});
      expect(listed['count'], 1);
      final listedNotes = listed['notes'] as List;
      expect(listedNotes.first['title'], 'مهمة اليوم');
      expect(listedNotes.first['source'], 'agent');

      final updated = await registry.execute('manage_notes', {
        'action': 'update',
        'title': 'مهمة اليوم',
        'content': 'تم إنجاز التقرير',
      });
      expect(updated['status'], 'updated');
      expect(notesChangedCalls, 2);

      final refreshed =
          await registry.execute('manage_notes', {'action': 'list'});
      expect((refreshed['notes'] as List).first['preview'], 'تم إنجاز التقرير');

      final deleted = await registry.execute('manage_notes', {
        'action': 'delete',
        'title': 'مهمة اليوم',
      });
      expect(deleted['status'], 'deleted');
      expect(deleted['remaining_count'], 0);
      expect(notesChangedCalls, 3);

      final afterDelete =
          await registry.execute('manage_notes', {'action': 'list'});
      expect(afterDelete['count'], 0);
    });

    test('الإنشاء بحقول ناقصة يعيد خطأ', () async {
      final result = await registry
          .execute('manage_notes', {'action': 'create', 'title': 'عنوان فقط'});
      expect(result.containsKey('error'), isTrue);
      expect(notesChangedCalls, 0);
    });
  });

  group('أداة تشغيل الكود', () {
    test('تشغيل بايثون يعيد المخرجات ورمز الخروج', () async {
      final result = await registry.execute('run_code', {
        'language': 'python',
        'code': 'print(3+4)',
      });
      expect(result['status'], 'success');
      expect(result['exit_code'], 0);
      expect(result['stdout'], contains('7'));
      expect(result['language'], 'python');
      expect(result['backend'], 'Wandbox');
    });

    test('يقبل الأسماء البديلة للغة مثل py و c++', () async {
      final result = await registry.execute('run_code', {
        'language': 'py',
        'code': 'print(1)',
      });
      expect(result['language'], 'python');
      expect(result.containsKey('error'), isFalse);
    });

    test('فشل التنفيذ ينعكس في الحالة مع تلميح الإصلاح', () async {
      final failing = AgentToolRegistry(
        client: http.Client(),
        storage: AgentStorage(),
        onNotesChanged: () {},
        codeRunner:
            CodeRunnerService(client: stubRunnerClient(stderrText: 'ZeroDivisionError', status: 1)),
      );
      final result = await failing.execute('run_code', {
        'language': 'python',
        'code': '1/0',
      });
      expect(result['status'], 'runtime_error');
      expect(result['exit_code'], 1);
      expect(result['stderr'], contains('ZeroDivisionError'));
      expect(result['hint'].toString(), contains('أصلح'));
    });

    test('اللغة غير المدعومة تعيد خطأ مع قائمة اللغات', () async {
      final result = await registry.execute('run_code', {
        'language': 'dart',
        'code': 'void main(){}',
      });
      expect(result.containsKey('error'), isTrue);
      expect(result['error'].toString(), contains('python'));
    });

    test('الكود الفارغ يعيد خطأ دون استدعاء الخدمة', () async {
      final result = await registry.execute('run_code', {
        'language': 'python',
        'code': '',
      });
      expect(result['error'].toString(), isNotEmpty);
    });
  });

  group('أداة مكتبة الأكواد', () {
    test('حفظ ثم قائمة ثم جلب ثم حذف مع إشعارات التغيير', () async {
      final saved = await registry.execute('manage_code', {
        'action': 'save',
        'title': 'دالة الجمع',
        'language': 'python',
        'content': 'def add(a, b):\n    return a + b',
      });
      expect(saved['status'], 'saved');
      expect(codeChangedCalls, 1);

      final listed = await registry.execute('manage_code', {'action': 'list'});
      expect(listed['count'], 1);
      expect(
        (listed['snippets'] as List).first['title'],
        'دالة الجمع',
      );

      final fetched = await registry.execute('manage_code', {
        'action': 'get',
        'title': 'دالة الجمع',
      });
      expect(fetched['content'], contains('return a + b'));

      final deleted = await registry
          .execute('manage_code', {'action': 'delete', 'title': 'دالة الجمع'});
      expect(deleted['status'], 'deleted');
      expect(deleted['remaining_count'], 0);
      // حفظ وحذف فقط يستدعيان إشعار التغيير؛ القائمة والجلب للقراءة فقط.
      expect(codeChangedCalls, 2);
    });

    test('حفظ بنفس العنوان يحدّث المقتطف بدل تكراره', () async {
      await registry.execute('manage_code', {
        'action': 'save',
        'title': 'تلوين',
        'language': 'js',
        'content': 'console.log(1)',
      });
      final updated = await registry.execute('manage_code', {
        'action': 'save',
        'title': 'تلوين',
        'language': 'js',
        'content': 'console.log(2)',
      });
      expect(updated['status'], 'updated');

      final listed = await registry.execute('manage_code', {'action': 'list'});
      expect(listed['count'], 1);
      expect(
        (listed['snippets'] as List).first['preview'],
        contains('console.log(2)'),
      );
    });

    test('الحفظ بحقول ناقصة يعيد خطأ', () async {
      final result = await registry.execute('manage_code', {
        'action': 'save',
        'title': 'بدون محتوى',
      });
      expect(result.containsKey('error'), isTrue);
      expect(codeChangedCalls, 0);
    });

    test('جلب مقتطف غير موجود يعيد خطأ', () async {
      final result = await registry
          .execute('manage_code', {'action': 'get', 'title': 'مجهول'});
      expect(result['error'], isNotNull);
    });
  });

  group('مساعدات السجل الثابتة', () {
    test('arabicTitleFor للأدوات المعروفة وغير المعروفة', () {
      expect(AgentToolRegistry.arabicTitleFor('calculate'), 'الحاسبة الرياضية');
      expect(AgentToolRegistry.arabicTitleFor('run_code'), 'تشغيل الكود');
      expect(AgentToolRegistry.arabicTitleFor('manage_code'), 'مكتبة الأكواد');
      expect(AgentToolRegistry.arabicTitleFor('mystery'), 'mystery');
    });

    test('summarizeArgs يعرض أسماء المعاملات', () {
      final summary =
          AgentToolRegistry.summarizeArgs('x', {'city': 'الرياض'});
      expect(summary, contains('city'));
      expect(summary, contains('الرياض'));
      expect(AgentToolRegistry.summarizeArgs('x', const {}), 'بدون معاملات');
    });

    test('مخططات الأدوات تغطي الأدوات الإحدى عشرة المدمجة', () {
      final names = registry.openAiToolSchemas
          .map((s) => (s['function'] as Map)['name'] as String)
          .toSet();
      expect(
        names,
        containsAll(const [
          'wikipedia_search',
          'web_search',
          'read_webpage',
          'get_weather',
          'convert_currency',
          'calculate',
          'get_current_datetime',
          'analyze_text',
          'manage_notes',
          'run_code',
          'manage_code',
        ]),
      );
      expect(names.length, 11);
    });
  });
}
