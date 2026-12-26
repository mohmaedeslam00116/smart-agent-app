import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'code_runner.dart';
import 'models.dart';
import 'storage.dart';

/// شاشة مكتبة الأكواد: كل مقتطفات الكود المحفوظة + بيئة تشغيل تفاعلية.
class CodeLibraryScreen extends StatefulWidget {
  final List<CodeSnippet> snippets;
  final Future<void> Function(List<CodeSnippet> snippets) onUpdateSnippets;
  final CodeRunnerService codeRunner;
  final String codeRunnerUrl;

  const CodeLibraryScreen({
    super.key,
    required this.snippets,
    required this.onUpdateSnippets,
    required this.codeRunner,
    required this.codeRunnerUrl,
  });

  @override
  State<CodeLibraryScreen> createState() => _CodeLibraryScreenState();
}

class _CodeLibraryScreenState extends State<CodeLibraryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<CodeSnippet> get _filtered {
    if (_query.trim().isEmpty) return widget.snippets;
    final q = _query.trim().toLowerCase();
    return widget.snippets
        .where(
          (s) =>
              s.title.toLowerCase().contains(q) ||
              s.language.toLowerCase().contains(q) ||
              s.content.toLowerCase().contains(q),
        )
        .toList();
  }

  String _languageLabel(String raw) {
    final canonical = CodeRunnerService.normalizeLanguage(raw);
    final spec = canonical == null
        ? null
        : CodeRunnerService.specFor(canonical);
    return spec == null ? raw : '${spec.arabicName} (${spec.id})';
  }

  Future<void> _deleteSnippet(CodeSnippet snippet) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف المقتطف'),
        content: Text('هل تريد حذف "${snippet.title}" نهائياً؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.onUpdateSnippets(
      widget.snippets.where((s) => s.id != snippet.id).toList(),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حذف المقتطف'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _shareSnippet(CodeSnippet snippet) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: snippet.content,
          title: snippet.title,
          subject: snippet.title,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر فتح نافذة المشاركة.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _openPlayground({CodeSnippet? initial}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CodePlaygroundPage(
          codeRunner: widget.codeRunner,
          codeRunnerUrl: widget.codeRunnerUrl,
          initialSnippet: initial,
          onSave: _saveFromPlayground,
        ),
      ),
    );
  }

  Future<void> _saveFromPlayground(CodeSnippet snippet) async {
    final list = [...widget.snippets];
    final idx = list.indexWhere((s) => s.id == snippet.id);
    if (idx == -1) {
      list.insert(0, snippet);
    } else {
      list[idx] = snippet;
    }
    await widget.onUpdateSnippets(list);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ المقتطف في المكتبة'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snippets = _filtered;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مكتبة الأكواد'),
        actions: [
          IconButton(
            tooltip: 'تشغيل كود جديد',
            icon: const Icon(Icons.add),
            onPressed: () => _openPlayground(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openPlayground(),
        icon: const Icon(Icons.terminal),
        label: const Text('تشغيل كود'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'ابحث في العنوان أو اللغة أو الكود...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  '${widget.snippets.length} مقتطف محفوظ',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: snippets.isEmpty
                ? _buildEmptyState(theme)
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    itemCount: snippets.length,
                    itemBuilder: (ctx, i) {
                      final s = snippets[i];
                      return _SnippetCard(
                        snippet: s,
                        languageLabel: _languageLabel(s.language),
                        onDelete: () => _deleteSnippet(s),
                        onShare: () => _shareSnippet(s),
                        onOpen: () => _openPlayground(initial: s),
                        onCopy: () {
                          Clipboard.setData(ClipboardData(text: s.content));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('تم نسخ الكود'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.terminal,
              size: 64,
              color: theme.colorScheme.primary.withAlpha(140),
            ),
            const SizedBox(height: 14),
            Text(
              widget.snippets.isEmpty
                  ? 'لا توجد أكواد محفوظة بعد'
                  : 'لا توجد نتائج مطابقة للبحث',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              widget.snippets.isEmpty
                  ? 'اطلب من الوكيل كتابة كود واحفظه من المحادثة، أو افتح بيئة التشغيل واكتب كودك بنفسك في أكثر من 30 لغة.'
                  : 'جرّب كلمة بحث أخرى.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SnippetCard extends StatelessWidget {
  final CodeSnippet snippet;
  final String languageLabel;
  final VoidCallback onDelete;
  final VoidCallback onShare;
  final VoidCallback onOpen;
  final VoidCallback onCopy;

  const _SnippetCard({
    required this.snippet,
    required this.languageLabel,
    required this.onDelete,
    required this.onShare,
    required this.onOpen,
    required this.onCopy,
  });

  String get _dateText {
    final d = snippet.updatedAt;
    return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = snippet.content.length > 220
        ? '${snippet.content.substring(0, 220)}...'
        : snippet.content;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      snippet.title,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      languageLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF161B22),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    preview,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: Color(0xFFE6EDF3),
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    '$_dateText • ${snippet.source == 'agent' ? 'من الوكيل' : (snippet.source == 'chat' ? 'من محادثة' : 'يدوي')}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  _iconAction(theme, Icons.copy, 'نسخ', onCopy),
                  _iconAction(theme, Icons.share, 'مشاركة', onShare),
                  _iconAction(theme, Icons.delete_outline, 'حذف', onDelete),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconAction(
    ThemeData theme,
    IconData icon,
    String tooltip,
    VoidCallback onTap,
  ) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      iconSize: 18,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      color: theme.colorScheme.onSurfaceVariant,
      icon: Icon(icon),
      onPressed: onTap,
    );
  }
}

/// بيئة تشغيل تفاعلية: محرر كود + اختيار لغة + مدخلات + مخرجات حقيقية.
class CodePlaygroundPage extends StatefulWidget {
  final CodeRunnerService codeRunner;
  final String codeRunnerUrl;
  final CodeSnippet? initialSnippet;
  final Future<void> Function(CodeSnippet snippet) onSave;

  const CodePlaygroundPage({
    super.key,
    required this.codeRunner,
    required this.codeRunnerUrl,
    required this.onSave,
    this.initialSnippet,
  });

  @override
  State<CodePlaygroundPage> createState() => _CodePlaygroundPageState();
}

class _CodePlaygroundPageState extends State<CodePlaygroundPage> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _stdinCtrl;
  late String _language;

  bool _running = false;
  CodeRunResult? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSnippet;
    _titleCtrl = TextEditingController(text: initial?.title ?? '');
    final initialLang =
        initial == null ? null : CodeRunnerService.normalizeLanguage(initial.language);
    _language = initialLang ?? 'python';
    _codeCtrl = TextEditingController(text: initial?.content ?? '');
    _stdinCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _codeCtrl.dispose();
    _stdinCtrl.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (_codeCtrl.text.trim().isEmpty) {
      setState(() => _error = 'اكتب كوداً أولاً.');
      return;
    }
    setState(() {
      _running = true;
      _result = null;
      _error = null;
    });
    try {
      final result = await widget.codeRunner.runCode(
        language: _language,
        code: _codeCtrl.text,
        stdin: _stdinCtrl.text,
        customPistonUrl: widget.codeRunnerUrl,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _running = false;
      });
    } on CodeRunnerException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _running = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'حدث خطأ غير متوقع أثناء تشغيل الكود.';
        _running = false;
      });
    }
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أدخل عنواناً للمقتطف قبل الحفظ.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    if (_codeCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا يمكن حفظ مقتطف فارغ.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    final snippet = CodeSnippet(
      id: widget.initialSnippet?.id ?? AgentStorage.generateId(),
      title: title,
      language: _language,
      content: _codeCtrl.text,
      updatedAt: DateTime.now(),
      source: 'user',
    );
    await widget.onSave(snippet);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initialSnippet == null ? 'بيئة تشغيل الكود' : 'تعديل المقتطف'),
        actions: [
          IconButton(
            tooltip: 'حفظ في المكتبة',
            icon: const Icon(Icons.bookmark_add_outlined),
            onPressed: _save,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                labelText: 'عنوان المقتطف (للحفظ)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _language,
              decoration: InputDecoration(
                labelText: 'لغة الكود',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                isDense: true,
              ),
              items: [
                for (final spec in CodeRunnerService.languages)
                  DropdownMenuItem(
                    value: spec.id,
                    child: Text('${spec.arabicName} (${spec.id})'),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _language = v);
              },
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF161B22),
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  controller: _codeCtrl,
                  maxLines: null,
                  minLines: 10,
                  expands: false,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    color: Color(0xFFE6EDF3),
                  ),
                  decoration: const InputDecoration(
                    hintText: '// اكتب الكود هنا ثم اضغط تشغيل',
                    hintStyle: TextStyle(color: Color(0xFF6E7681)),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            ExpansionTile(
              dense: true,
              title: Text(
                'مدخلات البرنامج (stdin)',
                style: theme.textTheme.labelLarge,
              ),
              children: [
                TextField(
                  controller: _stdinCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    isDense: true,
                    hintText: 'قيم تُمرر للبرنامج عبر الإدخال القياسي',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _running ? null : _run,
              icon: _running
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.play_arrow),
              label: const Text('تشغيل الكود'),
            ),
            const SizedBox(height: 16),
            if (_running)
              Center(
                child: Column(
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 10),
                    Text(
                      'جاري التنفيذ في بيئة حقيقية...',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              )
            else if (_error != null)
              _PlaygroundOutput(
                title: 'خطأ',
                color: theme.colorScheme.error,
                content: _error!,
              )
            else if (_result != null) ...[
              Row(
                children: [
                  Icon(
                    _result!.succeeded
                        ? Icons.check_circle
                        : Icons.error_outline,
                    color: _result!.succeeded
                        ? Colors.green
                        : theme.colorScheme.error,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${_result!.statusLabel} • ${_result!.backend} • ${_result!.compiler}',
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_result!.stdout.trim().isNotEmpty)
                _PlaygroundOutput(
                  title: 'المخرجات (stdout)',
                  color: theme.colorScheme.primary,
                  content: _result!.stdout,
                ),
              if (_result!.stderr.trim().isNotEmpty) ...[
                if (_result!.stdout.trim().isNotEmpty)
                  const SizedBox(height: 10),
                _PlaygroundOutput(
                  title: 'الأخطاء (stderr)',
                  color: theme.colorScheme.error,
                  content: _result!.stderr,
                ),
              ],
              if (_result!.hasCompileError) ...[
                const SizedBox(height: 10),
                _PlaygroundOutput(
                  title: 'خطأ الترجمة (compile)',
                  color: theme.colorScheme.error,
                  content: _result!.compileError,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _PlaygroundOutput extends StatelessWidget {
  final String title;
  final String content;
  final Color color;

  const _PlaygroundOutput({
    required this.title,
    required this.content,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SelectableText(
              content,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
            ),
          ),
        ),
      ],
    );
  }
}
