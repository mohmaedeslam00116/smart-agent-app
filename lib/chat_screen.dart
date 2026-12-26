import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'agent_service.dart';
import 'code_runner.dart';
import 'highlighter.dart';
import 'models.dart';
import 'storage.dart';
import 'tools.dart';

class ChatScreen extends StatefulWidget {
  final AgentSettings settings;
  final List<ChatSession> sessions;
  final String activeSessionId;
  final AgentService agentService;
  final CodeRunnerService codeRunner;
  final Future<void> Function(CodeSnippet snippet) onSaveCode;
  final Future<void> Function(AgentSettings settings) onUpdateSettings;
  final Future<void> Function(List<ChatSession> sessions) onUpdateSessions;
  final ValueChanged<String> onSelectSession;
  final Future<void> Function() onOpenSettings;

  const ChatScreen({
    super.key,
    required this.settings,
    required this.sessions,
    required this.activeSessionId,
    required this.agentService,
    required this.codeRunner,
    required this.onSaveCode,
    required this.onUpdateSettings,
    required this.onUpdateSessions,
    required this.onSelectSession,
    required this.onOpenSettings,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  bool _isRunning = false;
  bool _cancelRequested = false;
  String _liveStatus = '';
  String _liveText = '';
  List<ToolExecution> _liveTools = [];

  static const List<String> _starterPrompts = [
    'اكتب دالة بايثون تحسب أول عدد أولي أكبر من مليون ثم شغّلها وتحقق من الناتج',
    'ابحث في الويب عن أحدث تطورات الذكاء الاصطناعي هذا الأسبوع ولخّصها لي',
    'اكتب برنامج C++ يرتب مصفوفة ثم نفّذه وتأكد من صحة المخرجات',
    'اكتب سكربت bash يطبع أكبر 5 مجلدات حجماً في المسار الحالي وجرّبه',
    'ما حالة الطقس اليوم في الرياض؟',
    'احسب (1250 * 0.15) + sqrt(144) واحفظ الناتج في ملاحظة جديدة',
  ];

  ChatSession get _activeSession {
    return widget.sessions.firstWhere(
      (s) => s.id == widget.activeSessionId,
      orElse: () => widget.sessions.first,
    );
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _updateSession(ChatSession updatedSession) async {
    final list = widget.sessions
        .map((s) => s.id == updatedSession.id ? updatedSession : s)
        .toList();
    await widget.onUpdateSessions(list);
  }

  Future<void> _createNewChat() async {
    if (_isRunning) {
      _cancelRequested = true;
    }
    final fresh = ChatSession(
      id: AgentStorage.generateId(),
      title: 'محادثة جديدة',
      personaId: widget.settings.personaId,
      updatedAt: DateTime.now(),
    );
    final updated = [fresh, ...widget.sessions];
    await widget.onUpdateSessions(updated);
    widget.onSelectSession(fresh.id);
    if (mounted) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _renameSession(ChatSession session) async {
    final ctrl = TextEditingController(text: session.title);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعادة تسمية المحادثة'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'العنوان',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final newTitle = ctrl.text.trim();
      if (newTitle.isNotEmpty) {
        await _updateSession(session.copyWith(title: newTitle));
      }
    }
    ctrl.dispose();
  }

  Future<void> _deleteSession(ChatSession session) async {
    if (_isRunning && session.id == widget.activeSessionId) {
      _cancelRequested = true;
    }
    final remaining = widget.sessions.where((s) => s.id != session.id).toList();
    if (remaining.isEmpty) {
      final fresh = ChatSession(
        id: AgentStorage.generateId(),
        title: 'محادثة جديدة',
        personaId: widget.settings.personaId,
        updatedAt: DateTime.now(),
      );
      await widget.onUpdateSessions([fresh]);
      widget.onSelectSession(fresh.id);
    } else {
      await widget.onUpdateSessions(remaining);
      if (session.id == widget.activeSessionId) {
        widget.onSelectSession(remaining.first.id);
      }
    }
  }

  Future<void> _selectPersona(AgentPersona persona) async {
    await widget.onUpdateSettings(widget.settings.copyWith(personaId: persona.id));
    await _updateSession(_activeSession.copyWith(personaId: persona.id));
  }

  Future<void> _sendMessage([String? presetText]) async {
    if (_isRunning) return;

    final text = (presetText ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;

    if (!widget.settings.isConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أضف مفتاح API في الإعدادات أولاً لبدء المحادثة.'),
        ),
      );
      await widget.onOpenSettings();
      return;
    }

    _inputCtrl.clear();

    final currentSession = _activeSession;
    final userMsg = ChatMessage(
      id: AgentStorage.generateId(),
      role: MessageRole.user,
      content: text,
      timestamp: DateTime.now(),
    );

    final isFirstMessage = currentSession.messages.isEmpty;
    final autoTitle = isFirstMessage
        ? (text.length > 38 ? '${text.substring(0, 38)}...' : text)
        : currentSession.title;

    final updatedMessages = [...currentSession.messages, userMsg];
    final updatedSession = currentSession.copyWith(
      title: autoTitle,
      updatedAt: DateTime.now(),
      messages: updatedMessages,
    );
    await _updateSession(updatedSession);

    await _runAgentTurn(targetSessionId: currentSession.id);
  }

  /// ينفّذ دورة الوكيل على الجلسة المحددة ويستقبل البث المباشر إن كان مفعّلاً،
  /// ثم يحفظ الرد النهائي (أو النص الجزئي عند الإيقاف) في الجلسة.
  Future<void> _runAgentTurn({required String targetSessionId}) async {
    final session = widget.sessions.firstWhere(
      (s) => s.id == targetSessionId,
      orElse: () => _activeSession,
    );
    final persona = AgentPersonas.byId(session.personaId);

    setState(() {
      _isRunning = true;
      _cancelRequested = false;
      _liveTools = [];
      _liveText = '';
      _liveStatus = 'جاري التفكير...';
    });
    _scrollToBottom();

    try {
      final result = await widget.agentService.runAgentTurn(
        settings: widget.settings,
        history: session.messages,
        persona: persona,
        isCancelled: () => _cancelRequested,
        onDelta: widget.settings.streamResponses
            ? (delta) {
                if (!mounted) return;
                setState(() {
                  if (_liveText.isEmpty) _liveStatus = '';
                  _liveText += delta;
                });
                _scrollToBottom();
              }
            : null,
        onToolEvent: (event) {
          if (!mounted) return;
          setState(() {
            final idx = _liveTools.indexWhere((t) => t.id == event.id);
            if (idx == -1) {
              _liveTools = [..._liveTools, event];
            } else {
              final copy = List<ToolExecution>.from(_liveTools);
              copy[idx] = event;
              _liveTools = copy;
            }
            _liveStatus = event.status == ToolStatus.running
                ? 'جاري استخدام ${event.title}...'
                : 'جاري تحليل نتائج ${event.title}...';
          });
          _scrollToBottom();
        },
      );

      if (!mounted) return;
      final assistantMsg = ChatMessage(
        id: AgentStorage.generateId(),
        role: MessageRole.assistant,
        content: result.content,
        timestamp: DateTime.now(),
        toolCalls: result.toolExecutions,
        modelUsed: result.modelUsed,
        notice: result.notice,
      );

      final target = widget.sessions.firstWhere(
        (s) => s.id == targetSessionId,
        orElse: () => _activeSession,
      );
      final finalSession = target.copyWith(
        updatedAt: DateTime.now(),
        messages: [...target.messages, assistantMsg],
      );
      await _updateSession(finalSession);
    } on AgentException catch (e) {
      if (!mounted) return;
      final target = widget.sessions.firstWhere(
        (s) => s.id == targetSessionId,
        orElse: () => _activeSession,
      );
      if (e.isCancellation && _liveText.trim().isNotEmpty) {
        // أوقف المستخدم التوليد بعد وصول نص جزئي: احفظه بدل فقدانه.
        final partialMsg = ChatMessage(
          id: AgentStorage.generateId(),
          role: MessageRole.assistant,
          content: _liveText.trim(),
          timestamp: DateTime.now(),
          toolCalls: _liveTools,
          notice: 'تم إيقاف التوليد قبل اكتمال الرد.',
        );
        await _updateSession(
          target.copyWith(
            updatedAt: DateTime.now(),
            messages: [...target.messages, partialMsg],
          ),
        );
      } else {
        final errMsg = ChatMessage(
          id: AgentStorage.generateId(),
          role: MessageRole.assistant,
          content: '',
          timestamp: DateTime.now(),
          toolCalls: _liveTools,
          errorText: e.message,
        );
        await _updateSession(
          target.copyWith(
            updatedAt: DateTime.now(),
            messages: [...target.messages, errMsg],
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      final target = widget.sessions.firstWhere(
        (s) => s.id == targetSessionId,
        orElse: () => _activeSession,
      );
      final errMsg = ChatMessage(
        id: AgentStorage.generateId(),
        role: MessageRole.assistant,
        content: '',
        timestamp: DateTime.now(),
        toolCalls: _liveTools,
        errorText: 'حدث خطأ غير متوقع: $e',
      );
      await _updateSession(
        target.copyWith(
          updatedAt: DateTime.now(),
          messages: [...target.messages, errMsg],
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isRunning = false;
          _cancelRequested = false;
          _liveTools = [];
          _liveText = '';
          _liveStatus = '';
        });
        _scrollToBottom();
      }
    }
  }

  Future<void> _shareActiveSession() async {
    final session = _activeSession;
    if (session.messages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا توجد رسائل لتصديرها في هذه المحادثة بعد.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: formatSessionForExport(session),
          title: 'محادثة: ${session.title}',
          subject: 'محادثة: ${session.title}',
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

  Future<void> _regenerateLast() async {
    if (_isRunning) return;
    final msgs = List<ChatMessage>.from(_activeSession.messages);
    if (msgs.isEmpty) return;
    if (msgs.last.role == MessageRole.assistant) {
      msgs.removeLast();
      await _updateSession(_activeSession.copyWith(messages: msgs));
    }
    if (msgs.isNotEmpty && msgs.last.role == MessageRole.user) {
      // السجل ينتهي برسالة المستخدم بالفعل؛ أعد التوليد دون تكرارها.
      await _runAgentTurn(targetSessionId: _activeSession.id);
    }
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final p = dt.hour >= 12 ? 'م' : 'ص';
    return '$h:$m $p';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = _activeSession;
    final activePersona = AgentPersonas.byId(session.personaId);
    final isWide = MediaQuery.of(context).size.width > 720;
    final horizontalPad = isWide
        ? (MediaQuery.of(context).size.width - 680) / 2
        : 12.0;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              activePersona.name,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              widget.settings.isConfigured
                  ? '${widget.settings.providerName} • ${widget.settings.model}'
                  : 'غير متصل • اضغط الإعدادات لإضافة المفتاح',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: widget.settings.isConfigured
                    ? theme.colorScheme.primary
                    : theme.colorScheme.error,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'محادثة جديدة',
            icon: const Icon(Icons.add),
            onPressed: _createNewChat,
          ),
          IconButton(
            tooltip: 'تصدير المحادثة',
            icon: const Icon(Icons.share),
            onPressed: _shareActiveSession,
          ),
          IconButton(
            tooltip: widget.settings.darkMode ? 'الوضع الفاتح' : 'الوضع الداكن',
            icon: Icon(
              widget.settings.darkMode ? Icons.light_mode : Icons.dark_mode,
            ),
            onPressed: () {
              widget.onUpdateSettings(
                widget.settings.copyWith(darkMode: !widget.settings.darkMode),
              );
            },
          ),
          IconButton(
            tooltip: 'الإعدادات',
            icon: const Icon(Icons.settings),
            onPressed: widget.onOpenSettings,
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_awesome,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'سجل المحادثات',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      onPressed: _createNewChat,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('جديدة'),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  itemCount: widget.sessions.length,
                  itemBuilder: (ctx, i) {
                    final item = widget.sessions[i];
                    final selected = item.id == widget.activeSessionId;
                    return ListTile(
                      selected: selected,
                      selectedTileColor:
                          theme.colorScheme.primaryContainer.withAlpha(110),
                      leading: Icon(
                        AgentPersonas.byId(item.personaId).icon,
                        size: 20,
                      ),
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${item.messages.length} رسائل • ${item.updatedAt.year}/${item.updatedAt.month.toString().padLeft(2, '0')}/${item.updatedAt.day.toString().padLeft(2, '0')}',
                        style: theme.textTheme.labelSmall,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'إعادة تسمية',
                            icon: const Icon(Icons.edit, size: 18),
                            onPressed: () => _renameSession(item),
                          ),
                          IconButton(
                            tooltip: 'حذف',
                            icon: Icon(
                              Icons.delete,
                              size: 18,
                              color: theme.colorScheme.error,
                            ),
                            onPressed: () => _deleteSession(item),
                          ),
                        ],
                      ),
                      onTap: () {
                        widget.onSelectSession(item.id);
                        Navigator.of(context).pop();
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          if (!widget.settings.isConfigured)
            Container(
              width: double.infinity,
              margin: EdgeInsets.fromLTRB(horizontalPad, 8, horizontalPad, 0),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.key,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'أضف مفتاح API من الإعدادات لتفعيل الوكيل الذكي.',
                      style: TextStyle(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  FilledButton(
                    onPressed: widget.onOpenSettings,
                    child: const Text('الإعدادات'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: session.messages.isEmpty && !_isRunning
                ? _buildWelcomeView(theme, activePersona, horizontalPad)
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      12,
                      horizontalPad,
                      16,
                    ),
                    itemCount: session.messages.length + (_isRunning ? 1 : 0),
                    itemBuilder: (ctx, i) {
                      if (i == session.messages.length && _isRunning) {
                        return _LiveAgentProgressCard(
                          statusText: _liveStatus,
                          liveText: _liveText,
                          tools: _liveTools,
                        );
                      }
                      final msg = session.messages[i];
                      final isLastAssistant = msg.role == MessageRole.assistant &&
                          i == session.messages.length - 1;
                      return _MessageBubble(
                        message: msg,
                        timeText: _formatTime(msg.timestamp),
                        canRegenerate: isLastAssistant && !_isRunning,
                        onRegenerate: _regenerateLast,
                        codeRunner: widget.codeRunner,
                        codeRunnerUrl: widget.settings.codeRunnerUrl,
                        onSaveCode: widget.onSaveCode,
                      );
                    },
                  ),
          ),
          _buildComposer(theme, horizontalPad),
        ],
      ),
    );
  }

  Widget _buildWelcomeView(
    ThemeData theme,
    AgentPersona activePersona,
    double horizontalPad,
  ) {
    return ListView(
      padding: EdgeInsets.fromLTRB(horizontalPad, 18, horizontalPad, 16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                theme.colorScheme.primaryContainer,
                theme.colorScheme.secondaryContainer,
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: theme.colorScheme.onPrimary,
                    child: Icon(activePersona.icon),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'وكيل الذكاء',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          activePersona.shortDesc,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _CapabilityPill(
                    icon: Icons.public,
                    label: widget.settings.toolsEnabled
                        ? '9 أدوات حية مفعّلة'
                        : 'الوضع النصي فقط',
                  ),
                  const _CapabilityPill(
                    icon: Icons.note_alt,
                    label: 'ملاحظات محلية',
                  ),
                  const _CapabilityPill(
                    icon: Icons.history,
                    label: 'سجل محادثات',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('اختر شخصية الوكيل:', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: AgentPersonas.all.map((p) {
            final selected = p.id == activePersona.id;
            return ChoiceChip(
              avatar: Icon(p.icon, size: 18),
              label: Text(p.name),
              selected: selected,
              onSelected: (_) => _selectPersona(p),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        Text('جرّب مهام حقيقية الآن:', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        ..._starterPrompts.map(
          (prompt) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              elevation: 0,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _sendMessage(prompt),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        size: 18,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(prompt, style: theme.textTheme.bodyMedium),
                      ),
                      const Icon(Icons.chevron_left, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildComposer(ThemeData theme, double horizontalPad) {
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(horizontalPad, 8, horizontalPad, 10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _inputCtrl,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                decoration: InputDecoration(
                  hintText: 'اكتب رسالتك أو اطلب مهمة من الوكيل...',
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest
                      .withAlpha(110),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _isRunning
                ? FloatingActionButton.small(
                    heroTag: 'stop_btn',
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                    tooltip: 'إيقاف',
                    onPressed: () {
                      setState(() {
                        _cancelRequested = true;
                        _liveStatus = 'جاري الإيقاف...';
                      });
                    },
                    child: const Icon(Icons.stop),
                  )
                : FloatingActionButton.small(
                    heroTag: 'send_btn',
                    tooltip: 'إرسال',
                    onPressed: _sendMessage,
                    child: const Icon(Icons.send),
                  ),
          ],
        ),
      ),
    );
  }
}

class _CapabilityPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _CapabilityPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withAlpha(200),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.primary),
          const SizedBox(width: 5),
          Text(label, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _LiveAgentProgressCard extends StatelessWidget {
  final String statusText;
  final String liveText;
  final List<ToolExecution> tools;

  const _LiveAgentProgressCard({
    required this.statusText,
    required this.liveText,
    required this.tools,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        constraints: BoxConstraints(
          maxWidth: math.min(MediaQuery.of(context).size.width * 0.88, 560),
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withAlpha(120),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (tools.isNotEmpty) ...[
              _ToolCallsList(tools: tools),
              const SizedBox(height: 10),
            ],
            if (liveText.isEmpty)
              Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      statusText,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              )
            else
              SelectableText(
                liveText,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
              ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final String timeText;
  final bool canRegenerate;
  final VoidCallback onRegenerate;
  final CodeRunnerService codeRunner;
  final String codeRunnerUrl;
  final Future<void> Function(CodeSnippet snippet) onSaveCode;

  const _MessageBubble({
    required this.message,
    required this.timeText,
    required this.canRegenerate,
    required this.onRegenerate,
    required this.codeRunner,
    required this.codeRunnerUrl,
    required this.onSaveCode,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.role == MessageRole.user;

    return Align(
      alignment: isUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        constraints: BoxConstraints(
          maxWidth: math.min(MediaQuery.of(context).size.width * 0.88, 600),
        ),
        decoration: BoxDecoration(
          color: isUser
              ? theme.colorScheme.primary
              : message.errorText != null
                  ? theme.colorScheme.errorContainer
                  : theme.colorScheme.surfaceContainerHighest.withAlpha(110),
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(18),
            topEnd: const Radius.circular(18),
            bottomStart: Radius.circular(isUser ? 18 : 4),
            bottomEnd: Radius.circular(isUser ? 4 : 18),
          ),
          border: isUser
              ? null
              : Border.all(
                  color: message.errorText != null
                      ? theme.colorScheme.error.withAlpha(120)
                      : theme.colorScheme.outlineVariant,
                ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser && message.toolCalls.isNotEmpty) ...[
              _ToolCallsList(tools: message.toolCalls),
              const SizedBox(height: 10),
            ],
            if (message.errorText != null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline,
                    color: theme.colorScheme.onErrorContainer,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      message.errorText!,
                      style: TextStyle(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              )
            else if (isUser)
              SelectableText(
                message.content,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onPrimary,
                  height: 1.5,
                ),
              )
            else
              _MarkdownContent(
                text: message.content,
                codeRunner: codeRunner,
                codeRunnerUrl: codeRunnerUrl,
                onSaveCode: onSaveCode,
              ),
            if (!isUser && message.notice != null) ...[
              const SizedBox(height: 8),
              Text(
                message.notice!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.max,
              children: [
                Text(
                  timeText,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isUser
                        ? theme.colorScheme.onPrimary.withAlpha(200)
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (!isUser && message.modelUsed != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      message.modelUsed!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                if (message.content.isNotEmpty)
                  IconButton(
                    tooltip: 'نسخ الرد',
                    visualDensity: VisualDensity.compact,
                    iconSize: 17,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    color: isUser
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurfaceVariant,
                    icon: const Icon(Icons.copy),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: message.content));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تم نسخ النص'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                  ),
                if (canRegenerate)
                  IconButton(
                    tooltip: 'إعادة التوليد',
                    visualDensity: VisualDensity.compact,
                    iconSize: 17,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    color: theme.colorScheme.primary,
                    icon: const Icon(Icons.refresh),
                    onPressed: onRegenerate,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolCallsList extends StatelessWidget {
  final List<ToolExecution> tools;

  const _ToolCallsList({required this.tools});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: tools.map((t) => _SingleToolCard(exec: t, theme: theme)).toList(),
    );
  }
}

class _SingleToolCard extends StatefulWidget {
  final ToolExecution exec;
  final ThemeData theme;

  const _SingleToolCard({required this.exec, required this.theme});

  @override
  State<_SingleToolCard> createState() => _SingleToolCardState();
}

class _SingleToolCardState extends State<_SingleToolCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final exec = widget.exec;
    final hasPreview = exec.resultPreview != null &&
        exec.resultPreview!.isNotEmpty &&
        exec.status != ToolStatus.running;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: hasPreview ? () => setState(() => _expanded = !_expanded) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  if (exec.status == ToolStatus.running)
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: theme.colorScheme.primary,
                      ),
                    )
                  else
                    Icon(
                      exec.status == ToolStatus.success
                          ? Icons.check_circle
                          : Icons.error_outline,
                      size: 18,
                      color: exec.status == ToolStatus.success
                          ? Colors.green
                          : theme.colorScheme.error,
                    ),
                  const SizedBox(width: 8),
                  Icon(
                    AgentToolRegistry.iconFor(exec.name),
                    size: 16,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exec.title,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (exec.argsSummary.isNotEmpty)
                          Text(
                            exec.argsSummary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (hasPreview)
                    Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                ],
              ),
            ),
          ),
          if (_expanded && hasPreview)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Text(
                exec.resultPreview!,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MarkdownContent extends StatelessWidget {
  final String text;
  final CodeRunnerService codeRunner;
  final String codeRunnerUrl;
  final Future<void> Function(CodeSnippet snippet) onSaveCode;

  const _MarkdownContent({
    required this.text,
    required this.codeRunner,
    required this.codeRunnerUrl,
    required this.onSaveCode,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blocks = _parseBlocks(text);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks.map((block) {
        if (block.isCode) {
          return _CodeBlockView(
            block: block,
            codeRunner: codeRunner,
            codeRunnerUrl: codeRunnerUrl,
            onSaveCode: onSaveCode,
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: _buildRichLine(block.content, theme),
        );
      }).toList(),
    );
  }

  Widget _buildRichLine(String line, ThemeData theme) {
    var trimmed = line;
    var isHeading = false;
    var isBullet = false;

    if (trimmed.startsWith('### ')) {
      trimmed = trimmed.substring(4).trim();
      isHeading = true;
    } else if (trimmed.startsWith('## ')) {
      trimmed = trimmed.substring(3).trim();
      isHeading = true;
    } else if (trimmed.startsWith('# ')) {
      trimmed = trimmed.substring(2).trim();
      isHeading = true;
    } else if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
      trimmed = '• ${trimmed.substring(2).trim()}';
      isBullet = true;
    }

    final spans = _parseInlineSpans(trimmed, theme);
    final baseStyle = isHeading
        ? theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)
        : theme.textTheme.bodyMedium?.copyWith(height: 1.55);

    if (isBullet) {
      return Padding(
        padding: const EdgeInsets.only(right: 4),
        child: SelectableText.rich(TextSpan(style: baseStyle, children: spans)),
      );
    }
    return SelectableText.rich(TextSpan(style: baseStyle, children: spans));
  }

  List<InlineSpan> _parseInlineSpans(String input, ThemeData theme) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`)');
    var cursor = 0;

    for (final match in pattern.allMatches(input)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: input.substring(cursor, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(
          TextSpan(
            text: ' ${token.substring(1, token.length - 1)} ',
            style: TextStyle(
              fontFamily: 'monospace',
              backgroundColor:
                  theme.colorScheme.primary.withAlpha(32),
              color: theme.colorScheme.primary,
            ),
          ),
        );
      }
      cursor = match.end;
    }
    if (cursor < input.length) {
      spans.add(TextSpan(text: input.substring(cursor)));
    }
    return spans;
  }

  List<_MdBlock> _parseBlocks(String raw) {
    final blocks = <_MdBlock>[];
    final lines = raw.split('\n');
    var i = 0;
    while (i < lines.length) {
      final line = lines[i];
      if (line.trim().startsWith('```')) {
        final lang = line.trim().substring(3).trim();
        i++;
        final codeLines = <String>[];
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          codeLines.add(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        blocks.add(_MdBlock(isCode: true, lang: lang, content: codeLines.join('\n')));
      } else {
        if (line.trim().isNotEmpty) {
          blocks.add(_MdBlock(isCode: false, lang: '', content: line));
        } else if (blocks.isNotEmpty && !blocks.last.isCode) {
          blocks.add(_MdBlock(isCode: false, lang: '', content: ''));
        }
        i++;
      }
    }
    return blocks;
  }
}

class _MdBlock {
  final bool isCode;
  final String lang;
  final String content;

  const _MdBlock({
    required this.isCode,
    required this.lang,
    required this.content,
  });
}

/// كتلة كود داخل الرسالة: تلوين نحوي خفيف + أزرار نسخ وتشغيل وحفظ.
class _CodeBlockView extends StatelessWidget {
  final _MdBlock block;
  final CodeRunnerService codeRunner;
  final String codeRunnerUrl;
  final Future<void> Function(CodeSnippet snippet) onSaveCode;

  const _CodeBlockView({
    required this.block,
    required this.codeRunner,
    required this.codeRunnerUrl,
    required this.onSaveCode,
  });

  @override
  Widget build(BuildContext context) {
    final canonical = CodeRunnerService.normalizeLanguage(block.lang);
    final runnable = canonical != null;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 6, 2),
            child: Row(
              children: [
                const Icon(Icons.code, size: 14, color: Color(0xFF8B949E)),
                const SizedBox(width: 6),
                Text(
                  block.lang.isEmpty ? 'code' : block.lang,
                  style: const TextStyle(
                    color: Color(0xFF8B949E),
                    fontSize: 12,
                    fontFamily: 'monospace',
                  ),
                ),
                const Spacer(),
                if (runnable)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF3FB950),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 28),
                    ),
                    icon: const Icon(Icons.play_arrow, size: 16),
                    label: const Text('تشغيل'),
                    onPressed: () => _openRunSheet(context),
                  ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white70,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 28),
                  ),
                  icon: const Icon(Icons.bookmark_add_outlined, size: 14),
                  label: const Text('حفظ'),
                  onPressed: () => _saveSnippet(context),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white70,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 28),
                  ),
                  icon: const Icon(Icons.copy, size: 14),
                  label: const Text('نسخ'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: block.content));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('تم نسخ الكود'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: SelectableText.rich(
                TextSpan(
                  children: CodeHighlighter.highlight(
                    block.content,
                    block.lang,
                  ),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openRunSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _CodeRunSheet(
        language: block.lang,
        code: block.content,
        codeRunner: codeRunner,
        codeRunnerUrl: codeRunnerUrl,
      ),
    );
  }

  Future<void> _saveSnippet(BuildContext context) async {
    final canonical = CodeRunnerService.normalizeLanguage(block.lang);
    final title = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => _SnippetTitleDialog(
        validate: (value) =>
            value.trim().isEmpty ? 'أدخل عنواناً للمقتطف.' : null,
      ),
    );
    if (title == null) return;

    final snippet = CodeSnippet(
      id: AgentStorage.generateId(),
      title: title,
      language: canonical ?? block.lang.toLowerCase(),
      content: block.content,
      updatedAt: DateTime.now(),
      source: 'chat',
    );
    await onSaveCode(snippet);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ الكود في مكتبة الأكواد'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }
}

/// مربع حوار عنوان المقتطف؛ يملك وحدة التحكم الخاصة به لتفادي التخلص منها
/// أثناء انيميشن إغلاق النافذة.
class _SnippetTitleDialog extends StatefulWidget {
  final String? Function(String value) validate;

  const _SnippetTitleDialog({required this.validate});

  @override
  State<_SnippetTitleDialog> createState() => _SnippetTitleDialogState();
}

class _SnippetTitleDialogState extends State<_SnippetTitleDialog> {
  final TextEditingController _ctrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_ctrl.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('حفظ في مكتبة الأكواد'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _ctrl,
          autofocus: true,
          validator: (v) => widget.validate(v ?? ''),
          decoration: const InputDecoration(
            labelText: 'عنوان المقتطف',
            hintText: 'مثال: دالة تحويل درجات الحرارة',
            border: OutlineInputBorder(),
          ),
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}

/// نافذة سفلية تعرض الكود وتشغّله حقيقةً وتظهر المخرجات مباشرة.
class _CodeRunSheet extends StatefulWidget {
  final String language;
  final String code;
  final CodeRunnerService codeRunner;
  final String codeRunnerUrl;

  const _CodeRunSheet({
    required this.language,
    required this.code,
    required this.codeRunner,
    required this.codeRunnerUrl,
  });

  @override
  State<_CodeRunSheet> createState() => _CodeRunSheetState();
}

class _CodeRunSheetState extends State<_CodeRunSheet> {
  bool _running = false;
  CodeRunResult? _result;
  String? _error;

  Future<void> _run() async {
    setState(() {
      _running = true;
      _result = null;
      _error = null;
    });
    final sw = Stopwatch()..start();
    try {
      final result = await widget.codeRunner.runCode(
        language: widget.language,
        code: widget.code,
        customPistonUrl: widget.codeRunnerUrl,
      );
      sw.stop();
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.82,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                Icon(Icons.play_circle, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'تشغيل الكود (${widget.language})',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                FilledButton.icon(
                  onPressed: _running ? null : _run,
                  icon: _running
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.play_arrow, size: 18),
                  label: const Text('تشغيل'),
                ),
              ],
            ),
          ),
          const Divider(height: 20),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Text('الكود:', style: theme.textTheme.labelLarge),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  constraints: const BoxConstraints(maxHeight: 220),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161B22),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SingleChildScrollView(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: SelectableText.rich(
                        TextSpan(
                          children: CodeHighlighter.highlight(
                            widget.code,
                            widget.language,
                          ),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (_running) ...[
                  Center(
                    child: Column(
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 10),
                        Text(
                          'جاري تشغيل الكود في بيئة التنفيذ...',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ] else if (_error != null) ...[
                  _OutputSection(
                    title: 'خطأ',
                    content: _error!,
                    color: theme.colorScheme.error,
                  ),
                ] else if (_result != null) ...[
                  Row(
                    children: [
                      Icon(
                        _result!.succeeded
                            ? Icons.check_circle
                            : Icons.error_outline,
                        color: _result!.succeeded
                            ? Colors.green
                            : theme.colorScheme.error,
                        size: 18,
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
                    _OutputSection(
                      title: 'المخرجات (stdout)',
                      content: _result!.stdout,
                      color: theme.colorScheme.primary,
                    ),
                  if (_result!.stderr.trim().isNotEmpty) ...[
                    if (_result!.stdout.trim().isNotEmpty)
                      const SizedBox(height: 10),
                    _OutputSection(
                      title: 'الأخطاء (stderr)',
                      content: _result!.stderr,
                      color: theme.colorScheme.error,
                    ),
                  ],
                  if (_result!.hasCompileError) ...[
                    const SizedBox(height: 10),
                    _OutputSection(
                      title: 'خطأ الترجمة (compile)',
                      content: _result!.compileError,
                      color: theme.colorScheme.error,
                    ),
                  ],
                  if (_result!.stdout.trim().isEmpty &&
                      _result!.stderr.trim().isEmpty &&
                      !_result!.hasCompileError)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'لا توجد مخرجات نصية من البرنامج (رمز الخروج ${_result!.exitCode}).',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                ] else
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'اضغط تشغيل لتنفيذ الكود في بيئة حقيقية.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OutputSection extends StatelessWidget {
  final String title;
  final String content;
  final Color color;

  const _OutputSection({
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
