import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// تعريف لغة برمجة مدعومة في خدمة تشغيل الكود.
class CodeLanguageSpec {
  final String id;
  final String arabicName;
  final String wandboxLanguage;
  final List<String> aliases;

  /// بادئة أسماء المترجمات المفضلة في Wandbox (فارغة = أي مترجم مستقر).
  final String preferredCompilerPrefix;

  const CodeLanguageSpec({
    required this.id,
    required this.arabicName,
    required this.wandboxLanguage,
    required this.aliases,
    this.preferredCompilerPrefix = '',
  });
}

/// استثناء خاص بخدمة تشغيل الكود مع رسالة عربية جاهزة للعرض.
class CodeRunnerException implements Exception {
  final String message;
  final bool isNetworkError;

  const CodeRunnerException(this.message, {this.isNetworkError = false});

  @override
  String toString() => message;
}

/// نتيجة تنفيذ كود حقيقي عبر الخدمة السحابية.
class CodeRunResult {
  final String language;
  final String compiler;
  final String backend;
  final int exitCode;
  final String stdout;
  final String stderr;
  final String compileError;
  final int durationMs;
  final bool stdoutTruncated;
  final bool stderrTruncated;

  const CodeRunResult({
    required this.language,
    required this.compiler,
    required this.backend,
    required this.exitCode,
    required this.stdout,
    required this.stderr,
    required this.compileError,
    required this.durationMs,
    this.stdoutTruncated = false,
    this.stderrTruncated = false,
  });

  bool get hasCompileError => compileError.trim().isNotEmpty;

  bool get succeeded => exitCode == 0 && !hasCompileError;

  /// صياغة مختصرة للحالة بالعربية.
  String get statusLabel {
    if (hasCompileError) return 'فشل الترجمة (Compile Error)';
    if (exitCode == 0) return 'نجح التنفيذ';
    return 'فشل التنفيذ برمز الخروج $exitCode';
  }

  /// الحد الأقصى لطول المخرجات المعادة للنموذج حتى لا تستهلك الرسائل.
  static const int _toolOutputLimit = 3000;

  static String _clip(String raw) => raw.length > _toolOutputLimit
      ? '${raw.substring(0, _toolOutputLimit)}\n... (تم اقتصاص المخرجات الطويلة)'
      : raw;

  /// تمثيل JSON للنتيجة يُغذّى إلى النموذج كناتج أداة run_code.
  Map<String, dynamic> toToolJson() => {
        'language': language,
        'compiler': compiler,
        'backend': backend,
        'status': hasCompileError
            ? 'compile_error'
            : (exitCode == 0 ? 'success' : 'runtime_error'),
        'exit_code': exitCode,
        'stdout': _clip(stdout),
        'stderr': _clip(stderr),
        if (hasCompileError) 'compile_error': _clip(compileError),
        'duration_seconds': (durationMs / 1000).toStringAsFixed(1),
        'hint': hasCompileError
            ? 'أصلح خطأ الترجمة ثم أعد التنفيذ.'
            : (exitCode == 0
                ? 'انتهى البرنامج بنجاح بهذه المخرجات.'
                : 'راجع رسائل الخطأ في stderr، أصلح الكود ثم أعد التنفيذ.'),
      };
}

/// خدمة تشغيل الكود البرمجي عبر Wandbox (مجانية دون مفتاح) أو عبر خادم
/// Piston مخصص يستضيفه المستخدم بنفسه (يدعم 300+ لغة).
class CodeRunnerService {
  static const String _wandboxBase = 'https://wandbox.org/api';

  final http.Client _client;

  /// كاش قائمة المترجمات مع مدة صلاحية لتجنب طلبها في كل تنفيذ.
  static List<Map<String, dynamic>>? _wandboxCompilers;
  static DateTime _wandboxFetchedAt = DateTime.fromMillisecondsSinceEpoch(0);
  static List<Map<String, dynamic>>? _pistonRuntimes;
  static DateTime _pistonFetchedAt = DateTime.fromMillisecondsSinceEpoch(0);
  static const Duration _cacheTtl = Duration(minutes: 30);

  CodeRunnerService({http.Client? client}) : _client = client ?? http.Client();

  void dispose() {
    _client.close();
  }

  /// يفرغ كاش قوائم المترجمات (للاختبارات فقط).
  @visibleForTesting
  static void resetCacheForTesting() {
    _wandboxCompilers = null;
    _pistonRuntimes = null;
    _wandboxFetchedAt = DateTime.fromMillisecondsSinceEpoch(0);
    _pistonFetchedAt = DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// كتالوج اللغات المدعومة في الخدمة المدمجة (Wandbox).
  static const List<CodeLanguageSpec> languages = [
    CodeLanguageSpec(
      id: 'python',
      arabicName: 'بايثون',
      wandboxLanguage: 'Python',
      aliases: ['py', 'python3'],
      preferredCompilerPrefix: 'cpython-3.',
    ),
    CodeLanguageSpec(
      id: 'javascript',
      arabicName: 'جافاسكربت',
      wandboxLanguage: 'JavaScript',
      aliases: ['js', 'nodejs', 'node', 'ecmascript'],
      preferredCompilerPrefix: 'nodejs-',
    ),
    CodeLanguageSpec(
      id: 'typescript',
      arabicName: 'تايبسكربت',
      wandboxLanguage: 'TypeScript',
      aliases: ['ts'],
    ),
    CodeLanguageSpec(
      id: 'java',
      arabicName: 'جافا',
      wandboxLanguage: 'Java',
      aliases: ['openjdk'],
      preferredCompilerPrefix: 'openjdk-',
    ),
    CodeLanguageSpec(
      id: 'c',
      arabicName: 'سي',
      wandboxLanguage: 'C',
      aliases: [],
      preferredCompilerPrefix: 'gcc-',
    ),
    CodeLanguageSpec(
      id: 'cplusplus',
      arabicName: 'سي++',
      wandboxLanguage: 'C++',
      aliases: ['c++', 'cpp', 'cxx', 'cc'],
      preferredCompilerPrefix: 'gcc-',
    ),
    CodeLanguageSpec(
      id: 'csharp',
      arabicName: 'سي#',
      wandboxLanguage: 'C#',
      aliases: ['c#', 'cs', 'dotnet'],
      // مترجمات dotnetcore على Wandbox تتطلب هيكل مشروع كامل؛ mono يشغل ملف واحد.
      preferredCompilerPrefix: 'mono-',
    ),
    CodeLanguageSpec(
      id: 'go',
      arabicName: 'جو',
      wandboxLanguage: 'Go',
      aliases: ['golang'],
      preferredCompilerPrefix: 'go-',
    ),
    CodeLanguageSpec(
      id: 'rust',
      arabicName: 'راست',
      wandboxLanguage: 'Rust',
      aliases: ['rs'],
      preferredCompilerPrefix: 'rust-',
    ),
    CodeLanguageSpec(
      id: 'ruby',
      arabicName: 'روبي',
      wandboxLanguage: 'Ruby',
      aliases: ['rb'],
      preferredCompilerPrefix: 'ruby-',
    ),
    CodeLanguageSpec(
      id: 'php',
      arabicName: 'بي إتش بي',
      wandboxLanguage: 'PHP',
      aliases: [],
      preferredCompilerPrefix: 'php-',
    ),
    CodeLanguageSpec(
      id: 'lua',
      arabicName: 'لوا',
      wandboxLanguage: 'Lua',
      aliases: [],
      preferredCompilerPrefix: 'lua-',
    ),
    CodeLanguageSpec(
      id: 'bash',
      arabicName: 'باش (Shell)',
      wandboxLanguage: 'Bash script',
      aliases: ['sh', 'shell', 'zsh'],
      preferredCompilerPrefix: 'bash',
    ),
    CodeLanguageSpec(
      id: 'sql',
      arabicName: 'إس كيو إل (SQLite)',
      wandboxLanguage: 'SQL',
      aliases: ['sqlite', 'sqlite3'],
      preferredCompilerPrefix: 'sqlite-',
    ),
    CodeLanguageSpec(
      id: 'swift',
      arabicName: 'سويفت',
      wandboxLanguage: 'Swift',
      aliases: [],
      preferredCompilerPrefix: 'swift-',
    ),
    CodeLanguageSpec(
      id: 'haskell',
      arabicName: 'هاسكل',
      wandboxLanguage: 'Haskell',
      aliases: ['hs'],
      preferredCompilerPrefix: 'ghc-',
    ),
    CodeLanguageSpec(
      id: 'elixir',
      arabicName: 'إليكسير',
      wandboxLanguage: 'Elixir',
      aliases: ['ex'],
      preferredCompilerPrefix: 'elixir-',
    ),
    CodeLanguageSpec(
      id: 'erlang',
      arabicName: 'إرلانج',
      wandboxLanguage: 'Erlang',
      aliases: ['erl'],
      preferredCompilerPrefix: 'erlang-',
    ),
    CodeLanguageSpec(
      id: 'perl',
      arabicName: 'بيرل',
      wandboxLanguage: 'Perl',
      aliases: ['pl'],
      preferredCompilerPrefix: 'perl-',
    ),
    CodeLanguageSpec(
      id: 'r',
      arabicName: 'آر',
      wandboxLanguage: 'R',
      aliases: ['rlang'],
    ),
    CodeLanguageSpec(
      id: 'nim',
      arabicName: 'نِم',
      wandboxLanguage: 'Nim',
      aliases: [],
      preferredCompilerPrefix: 'nim-',
    ),
    CodeLanguageSpec(
      id: 'zig',
      arabicName: 'زيغ',
      wandboxLanguage: 'Zig',
      aliases: [],
      preferredCompilerPrefix: 'zig-',
    ),
    CodeLanguageSpec(
      id: 'scala',
      arabicName: 'سكالا',
      wandboxLanguage: 'Scala',
      aliases: [],
      preferredCompilerPrefix: 'scala-',
    ),
    CodeLanguageSpec(
      id: 'julia',
      arabicName: 'جوليا',
      wandboxLanguage: 'Julia',
      aliases: ['jl'],
      preferredCompilerPrefix: 'julia-',
    ),
    CodeLanguageSpec(
      id: 'pascal',
      arabicName: 'باسكال',
      wandboxLanguage: 'Pascal',
      aliases: ['fpc', 'objectpascal'],
      preferredCompilerPrefix: 'fpc-',
    ),
    CodeLanguageSpec(
      id: 'ocaml',
      arabicName: 'أوكامل',
      wandboxLanguage: 'OCaml',
      aliases: ['ml'],
      preferredCompilerPrefix: 'ocaml-',
    ),
    CodeLanguageSpec(
      id: 'd',
      arabicName: 'دي',
      wandboxLanguage: 'D',
      aliases: ['dlang'],
      preferredCompilerPrefix: 'ldc-',
    ),
    CodeLanguageSpec(
      id: 'crystal',
      arabicName: 'كريستال',
      wandboxLanguage: 'Crystal',
      aliases: ['cr'],
    ),
    CodeLanguageSpec(
      id: 'lisp',
      arabicName: 'ليسب',
      wandboxLanguage: 'Lisp',
      aliases: ['clisp', 'commonlisp'],
      preferredCompilerPrefix: 'sbcl-',
    ),
    CodeLanguageSpec(
      id: 'groovy',
      arabicName: 'غروفي',
      wandboxLanguage: 'Groovy',
      aliases: [],
    ),
  ];

  /// تحويل اسم لغة حر (py, C++, c#, golang...) إلى المعرف القياسي،
  /// أو null إذا كانت غير مدعومة.
  static String? normalizeLanguage(String raw) {
    final cleaned = raw.trim().toLowerCase();
    if (cleaned.isEmpty) return null;
    for (final spec in languages) {
      if (cleaned == spec.id || spec.aliases.contains(cleaned)) {
        return spec.id;
      }
    }
    return null;
  }

  static CodeLanguageSpec? specFor(String canonicalId) {
    for (final spec in languages) {
      if (spec.id == canonicalId) return spec;
    }
    return null;
  }

  static String fileExtensionFor(String canonicalId) {
    const map = {
      'python': '.py',
      'javascript': '.js',
      'typescript': '.ts',
      'java': '.java',
      'c': '.c',
      'cplusplus': '.cpp',
      'csharp': '.cs',
      'go': '.go',
      'rust': '.rs',
      'ruby': '.rb',
      'php': '.php',
      'lua': '.lua',
      'bash': '.sh',
      'sql': '.sql',
      'swift': '.swift',
      'haskell': '.hs',
      'elixir': '.exs',
      'erlang': '.erl',
      'perl': '.pl',
      'r': '.r',
      'nim': '.nim',
      'zig': '.zig',
      'scala': '.scala',
      'julia': '.jl',
      'pascal': '.pas',
      'ocaml': '.ml',
      'd': '.d',
      'crystal': '.cr',
      'lisp': '.lisp',
      'groovy': '.groovy',
    };
    return map[canonicalId] ?? '.txt';
  }

  /// أسماء اللغات المدعومة كنص للرسائل الإرشادية.
  static String get supportedLanguagesHint =>
      languages.map((l) => l.id).join('، ');

  bool _isCacheValid(DateTime fetchedAt) =>
      DateTime.now().difference(fetchedAt) < _cacheTtl;

  /// ينفذ كوداً حقيقياً ويعيد مخرجاته. عندما يكون [customPistonUrl] فارغاً
  /// تُستخدم الخدمة المدمجة Wandbox، وإلا يُستخدم خادم Piston المتوافق.
  Future<CodeRunResult> runCode({
    required String language,
    required String code,
    String stdin = '',
    String customPistonUrl = '',
  }) async {
    final canonical = normalizeLanguage(language);
    if (canonical == null) {
      throw CodeRunnerException(
        'اللغة "$language" غير مدعومة. اللغات المتاحة: $supportedLanguagesHint',
      );
    }
    if (code.trim().isEmpty) {
      throw const CodeRunnerException('لا يوجد كود لتشغيله.');
    }

    final customBase = customPistonUrl.trim();
    if (customBase.isNotEmpty) {
      return _runOnPiston(customBase, canonical, code, stdin);
    }
    return _runOnWandbox(canonical, code, stdin);
  }

  // ------------------------------------------------------------------
  // Wandbox (الافتراضي، مجاني دون مفتاح)
  // ------------------------------------------------------------------

  Future<CodeRunResult> _runOnWandbox(
    String canonical,
    String code,
    String stdin,
  ) async {
    final compiler = await _pickWandboxCompiler(canonical);

    final body = jsonEncode({
      'code': code,
      'compiler': compiler,
      if (stdin.trim().isNotEmpty) 'stdin': stdin,
    });

    final uri = Uri.parse('$_wandboxBase/compile.json');
    final Map<String, dynamic> decoded;
    try {
      final response = await _client
          .post(uri, headers: {'Content-Type': 'application/json'}, body: body)
          .timeout(const Duration(seconds: 50));
      decoded = _decodeJsonOrThrow(response.bodyBytes);
    } on SocketException {
      throw const CodeRunnerException(
        'لا يوجد اتصال بخدمة تشغيل الكود. تحقق من الإنترنت.',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const CodeRunnerException(
        'انتهت مهلة تشغيل الكود (قد يكون الكود بطيئاً أو فيه حلقة لا نهائية).',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw const CodeRunnerException(
        'تعذر الوصول إلى خدمة تشغيل الكود.',
        isNetworkError: true,
      );
    }

    final exitRaw = decoded['status']?.toString() ?? '1';
    final exitCode = int.tryParse(exitRaw) ?? 1;
    final stdout = (decoded['program_output'] ?? '').toString();
    final stderr = (decoded['program_error'] ?? '').toString();
    final compileErr = (decoded['compiler_error'] ?? '').toString();

    return CodeRunResult(
      language: canonical,
      compiler: compiler,
      backend: 'Wandbox',
      exitCode: exitCode,
      stdout: stdout,
      stderr: stderr,
      compileError: compileErr,
      durationMs: 0,
    );
  }

  /// يختار أفضل مترجم مستقر للغة من قائمة Wandbox مع الكاش.
  Future<String> _pickWandboxCompiler(String canonical) async {
    final spec = specFor(canonical)!;
    final compilers = await _fetchWandboxCompilers();
    return _selectCompilerName(compilers, spec);
  }

  static String _selectCompilerName(
    List<Map<String, dynamic>> compilers,
    CodeLanguageSpec spec,
  ) {
    final forLanguage = compilers
        .where((c) => c['language']?.toString() == spec.wandboxLanguage)
        .map((c) => c['name']?.toString() ?? '')
        .where((n) => n.isNotEmpty)
        .toList();

    var candidates =
        forLanguage.where((n) => !n.contains('head')).toList();
    if (spec.preferredCompilerPrefix.isNotEmpty) {
      final preferred = candidates
          .where((n) => n.startsWith(spec.preferredCompilerPrefix))
          .toList();
      if (preferred.isNotEmpty) candidates = preferred;
    }
    if (candidates.isEmpty) {
      if (forLanguage.isNotEmpty) return forLanguage.first;
      throw CodeRunnerException(
        'لم يتم العثور على مترجم للغة "${spec.arabicName}" في خدمة التشغيل.',
      );
    }

    candidates.sort((a, b) => _compareVersionNames(b, a));
    return candidates.first;
  }

  /// مقارنة أسماء الإصدارات رقمياً: gcc-13.2.0 يجب أن تكون أحدث من gcc-9.3.0.
  static int _compareVersionNames(String a, String b) {
    final numsA = _extractVersionNumbers(a);
    final numsB = _extractVersionNumbers(b);
    for (var i = 0; i < numsA.length && i < numsB.length; i++) {
      final cmp = numsA[i].compareTo(numsB[i]);
      if (cmp != 0) return cmp;
    }
    return numsA.length.compareTo(numsB.length);
  }

  static List<int> _extractVersionNumbers(String name) {
    final matches =
        RegExp(r'\d+').allMatches(name).map((m) => int.parse(m.group(0)!));
    return matches.take(4).toList();
  }

  Future<List<Map<String, dynamic>>> _fetchWandboxCompilers() async {
    if (_wandboxCompilers != null && _isCacheValid(_wandboxFetchedAt)) {
      return _wandboxCompilers!;
    }
    final uri = Uri.parse('$_wandboxBase/list.json');
    try {
      final response =
          await _client.get(uri).timeout(const Duration(seconds: 15));
      final decoded = _decodeJsonOrThrow(response.bodyBytes);
      if (decoded is List) {
        final list = decoded
            .whereType<Map<String, dynamic>>()
            .toList(growable: false);
        _wandboxCompilers = list;
        _wandboxFetchedAt = DateTime.now();
        return list;
      }
    } on SocketException {
      throw const CodeRunnerException(
        'تعذر جلب قائمة مترجمات Wandbox. تحقق من الإنترنت.',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const CodeRunnerException(
        'انتهت مهلة جلب قائمة المترجمات.',
        isNetworkError: true,
      );
    }
    throw const CodeRunnerException('تنسيق قائمة المترجمات غير متوقع.');
  }

  // ------------------------------------------------------------------
  // Piston (خادم مخصص يستضيفه المستخدم)
  // ------------------------------------------------------------------

  Future<CodeRunResult> _runOnPiston(
    String base,
    String canonical,
    String code,
    String stdin,
  ) async {
    final resolved = await _resolvePistonRuntime(base, canonical);
    final executeUri = _joinUrl(base, '/execute');

    final body = jsonEncode({
      'language': resolved['language'],
      'version': resolved['version'],
      'files': [
        {
          'name': 'main${fileExtensionFor(canonical)}',
          'content': code,
        },
      ],
      if (stdin.trim().isNotEmpty) 'stdin': stdin,
    });

    final sw = Stopwatch()..start();
    final Map<String, dynamic> decoded;
    try {
      final response = await _client
          .post(executeUri,
              headers: {'Content-Type': 'application/json'}, body: body)
          .timeout(const Duration(seconds: 50));
      sw.stop();
      decoded = _decodeJsonOrThrow(response.bodyBytes);
    } on SocketException {
      throw const CodeRunnerException(
        'لا يمكن الوصول إلى خادم تشغيل الكود المخصص. تحقق من العنوان والاتصال.',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const CodeRunnerException(
        'انتهت مهلة التشغيل على الخادم المخصص.',
        isNetworkError: true,
      );
    }

    final run = (decoded['run'] as Map<String, dynamic>?) ?? const {};
    final compile = (decoded['compile'] as Map<String, dynamic>?) ?? const {};
    final compileCode = (compile['code'] as num?)?.toInt() ?? 0;
    final compileErr = compileCode != 0
        ? ((compile['stderr'] ?? compile['output'] ?? '')).toString()
        : '';
    final exitCode = (run['code'] as num?)?.toInt() ?? (compileCode != 0 ? 1 : 0);

    return CodeRunResult(
      language: canonical,
      compiler: "${resolved['language']} ${resolved['version']}",
      backend: 'Piston',
      exitCode: exitCode,
      stdout: (run['stdout'] ?? '').toString(),
      stderr: (run['stderr'] ?? '').toString(),
      compileError: compileErr,
      durationMs: sw.elapsedMilliseconds,
    );
  }

  Future<Map<String, dynamic>> _resolvePistonRuntime(
    String base,
    String canonical,
  ) async {
    final spec = specFor(canonical)!;
    if (_pistonRuntimes != null && _isCacheValid(_pistonFetchedAt)) {
      final match = _matchPistonRuntime(_pistonRuntimes!, spec);
      if (match != null) return match;
      throw CodeRunnerException(
        'اللغة "${spec.arabicName}" غير متاحة على خادم Piston هذا. اللغات المتاحة: '
        '${supportedLanguagesHint}',
      );
    }

    final uri = _joinUrl(base, '/runtimes');
    try {
      final response = await _client.get(uri).timeout(const Duration(seconds: 15));
      final decoded = _decodeJsonOrThrow(response.bodyBytes);
      if (decoded is List) {
        final list =
            decoded.whereType<Map<String, dynamic>>().toList(growable: false);
        _pistonRuntimes = list;
        _pistonFetchedAt = DateTime.now();
        final match = _matchPistonRuntime(list, spec);
        if (match != null) return match;
      }
    } on SocketException {
      throw const CodeRunnerException(
        'تعذر جلب قائمة لغات خادم Piston. تحقق من العنوان.',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const CodeRunnerException(
        'انتهت مهلة جلب قائمة لغات الخادم المخصص.',
        isNetworkError: true,
      );
    }
    throw CodeRunnerException(
      'اللغة "${spec.arabicName}" غير متاحة على خادم Piston هذا.',
    );
  }

  static Map<String, dynamic>? _matchPistonRuntime(
    List<Map<String, dynamic>> runtimes,
    CodeLanguageSpec spec,
  ) {
    final names = <String>[spec.id, ...spec.aliases];
    for (final entry in runtimes) {
      final lang = (entry['language'] ?? '').toString().toLowerCase();
      if (names.contains(lang)) return entry;
    }
    // محاولة ثانية عبر قائمة الأسماء البديلة الخاصة بالخادم.
    for (final entry in runtimes) {
      final aliases = (entry['aliases'] as List?) ?? const [];
      for (final alias in aliases) {
        if (names.contains(alias.toString().toLowerCase())) return entry;
      }
    }
    return null;
  }

  // ------------------------------------------------------------------
  // أدوات مساعدة
  // ------------------------------------------------------------------

  static Uri _joinUrl(String base, String path) {
    var clean = base.trim();
    while (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    return Uri.parse('$clean$path');
  }

  static dynamic _decodeJsonOrThrow(List<int> bodyBytes) {
    final text = utf8.decode(bodyBytes);
    try {
      return jsonDecode(text);
    } catch (_) {
      throw const CodeRunnerException('استجابة غير متوقعة من خدمة تشغيل الكود.');
    }
  }
}
