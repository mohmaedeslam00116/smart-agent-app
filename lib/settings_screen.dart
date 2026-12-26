import 'package:flutter/material.dart';

import 'agent_service.dart';
import 'models.dart';

class SettingsScreen extends StatefulWidget {
  final AgentSettings initialSettings;
  final AgentService agentService;
  final Future<void> Function(AgentSettings settings) onSave;

  const SettingsScreen({
    super.key,
    required this.initialSettings,
    required this.agentService,
    required this.onSave,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _baseUrlCtrl;
  late final TextEditingController _apiKeyCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _customPromptCtrl;
  late final TextEditingController _codeRunnerUrlCtrl;

  late String _providerName;
  late double _temperature;
  late bool _toolsEnabled;
  late bool _autoFallback;
  late bool _streamResponses;
  late String _personaId;

  bool _obscureKey = true;
  bool _fetchingModels = false;
  bool _testingConn = false;
  bool _saving = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    final s = widget.initialSettings;
    _providerName = s.providerName;
    _baseUrlCtrl = TextEditingController(text: s.baseUrl);
    _apiKeyCtrl = TextEditingController(text: s.apiKey);
    _modelCtrl = TextEditingController(text: s.model);
    _customPromptCtrl = TextEditingController(text: s.customSystemPrompt);
    _codeRunnerUrlCtrl = TextEditingController(text: s.codeRunnerUrl);
    _temperature = s.temperature;
    _toolsEnabled = s.toolsEnabled;
    _autoFallback = s.autoFallbackWithoutTools;
    _streamResponses = s.streamResponses;
    _personaId = s.personaId;
  }

  @override
  void dispose() {
    _baseUrlCtrl.dispose();
    _apiKeyCtrl.dispose();
    _modelCtrl.dispose();
    _customPromptCtrl.dispose();
    _codeRunnerUrlCtrl.dispose();
    super.dispose();
  }

  AgentSettings _buildDraft() {
    return widget.initialSettings.copyWith(
      providerName: _providerName,
      baseUrl: _baseUrlCtrl.text.trim(),
      apiKey: _apiKeyCtrl.text.trim(),
      model: _modelCtrl.text.trim(),
      temperature: double.parse(_temperature.toStringAsFixed(2)),
      toolsEnabled: _toolsEnabled,
      autoFallbackWithoutTools: _autoFallback,
      streamResponses: _streamResponses,
      personaId: _personaId,
      customSystemPrompt: _customPromptCtrl.text.trim(),
      codeRunnerUrl: _codeRunnerUrlCtrl.text.trim(),
    );
  }

  void _applyPreset(ProviderPreset preset) {
    setState(() {
      _providerName = preset.name;
      if (preset.baseUrl.isNotEmpty) {
        _baseUrlCtrl.text = preset.baseUrl;
      }
      if (preset.defaultModel.isNotEmpty) {
        _modelCtrl.text = preset.defaultModel;
      }
      _statusMessage = null;
    });
  }

  Future<void> _fetchModels() async {
    final draft = _buildDraft();
    if (draft.baseUrl.isEmpty || draft.apiKey.isEmpty) {
      setState(() {
        _statusIsError = true;
        _statusMessage = 'أدخل رابط الـ Base URL ومفتاح API أولاً لجلب النماذج.';
      });
      return;
    }

    setState(() {
      _fetchingModels = true;
      _statusMessage = null;
    });

    try {
      final models = await widget.agentService.fetchModels(draft);
      if (!mounted) return;
      setState(() => _fetchingModels = false);

      if (models.isEmpty) {
        setState(() {
          _statusIsError = true;
          _statusMessage = 'لم يُرجع الخادم قائمة نماذج.';
        });
        return;
      }

      final selected = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => _ModelPickerSheet(
          models: models,
          currentModel: _modelCtrl.text.trim(),
        ),
      );
      if (selected != null && mounted) {
        setState(() {
          _modelCtrl.text = selected;
          _statusIsError = false;
          _statusMessage = 'تم اختيار النموذج: $selected';
        });
      }
    } on AgentException catch (e) {
      if (!mounted) return;
      setState(() {
        _fetchingModels = false;
        _statusIsError = true;
        _statusMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _fetchingModels = false;
        _statusIsError = true;
        _statusMessage = 'خطأ غير متوقع أثناء جلب النماذج: $e';
      });
    }
  }

  Future<void> _testConnection() async {
    final draft = _buildDraft();
    setState(() {
      _testingConn = true;
      _statusMessage = null;
    });

    try {
      final result = await widget.agentService.testConnection(draft);
      if (!mounted) return;
      setState(() {
        _testingConn = false;
        _statusIsError = false;
        _statusMessage = result;
      });
    } on AgentException catch (e) {
      if (!mounted) return;
      setState(() {
        _testingConn = false;
        _statusIsError = true;
        _statusMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testingConn = false;
        _statusIsError = true;
        _statusMessage = 'فشل الاختبار: $e';
      });
    }
  }

  Future<void> _save() async {
    final draft = _buildDraft();
    if (draft.baseUrl.isEmpty || draft.model.isEmpty) {
      setState(() {
        _statusIsError = true;
        _statusMessage = 'يجب إدخال رابط الـ Base URL واسم النموذج.';
      });
      return;
    }
    setState(() => _saving = true);
    await widget.onSave(draft);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activePreset = ProviderPresets.all.firstWhere(
      (p) => p.name == _providerName,
      orElse: () => ProviderPresets.all.first,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('إعدادات الوكيل والاتصال'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check, size: 18),
              label: const Text('حفظ'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text('مزود الذكاء الاصطناعي', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            'المزود الافتراضي هو Kilo Gateway — مفتاح واحد لمئات النماذج (Claude، GPT، GLM، Gemini وغيرها)، أو اختر مزوداً آخر متوافقاً مع OpenAI.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ProviderPresets.all.map((preset) {
              final selected = _providerName == preset.name;
              return ChoiceChip(
                label: Text(preset.name),
                selected: selected,
                onSelected: (_) => _applyPreset(preset),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _baseUrlCtrl,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'عنوان الـ Base URL',
              hintText: 'https://api.openai.com/v1',
              prefixIcon: Icon(Icons.public),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _apiKeyCtrl,
            textDirection: TextDirection.ltr,
            obscureText: _obscureKey,
            decoration: InputDecoration(
              labelText: 'مفتاح API Key',
              hintText: activePreset.hint,
              prefixIcon: const Icon(Icons.key),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: _obscureKey ? 'إظهار المفتاح' : 'إخفاء المفتاح',
                icon: Icon(
                  _obscureKey ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () => setState(() => _obscureKey = !_obscureKey),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _modelCtrl,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'اسم النموذج (Model ID)',
              hintText: 'z-ai/glm-5.4',
              prefixIcon: Icon(Icons.psychology),
              border: OutlineInputBorder(),
            ),
          ),
          if (activePreset.models.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: activePreset.models.map((modelId) {
                final selected = _modelCtrl.text.trim() == modelId;
                return ChoiceChip(
                  label: Text(
                    modelId,
                    textDirection: TextDirection.ltr,
                  ),
                  selected: selected,
                  onSelected: (_) => setState(() {
                    _modelCtrl.text = modelId;
                    _statusMessage = null;
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: 2),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _fetchingModels ? null : _fetchModels,
                  icon: _fetchingModels
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.tune, size: 18),
                  label: const Text('جلب النماذج'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _testingConn ? null : _testConnection,
                  icon: _testingConn
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle, size: 18),
                  label: const Text('اختبار الاتصال'),
                ),
              ),
            ],
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _statusIsError
                    ? theme.colorScheme.errorContainer
                    : theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    _statusIsError ? Icons.error_outline : Icons.check_circle,
                    color: _statusIsError
                        ? theme.colorScheme.onErrorContainer
                        : theme.colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _statusMessage!,
                      style: TextStyle(
                        color: _statusIsError
                            ? theme.colorScheme.onErrorContainer
                            : theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          Text('شخصية الوكيل', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          ...AgentPersonas.all.map((persona) {
            final selected = _personaId == persona.id;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _personaId = persona.id),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: selected
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.surfaceContainerHighest
                            .withAlpha(90),
                    border: Border.all(
                      color: selected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outlineVariant,
                      width: selected ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        persona.icon,
                        color: selected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              persona.name,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              persona.shortDesc,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (selected)
                        Icon(
                          Icons.check_circle,
                          color: theme.colorScheme.primary,
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 16),
          Text('القدرات والسلوك', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('تفعيل أدوات الوكيل المدمجة'),
            subtitle: const Text(
              'تشغيل الكود الحي، بحث الويب، قراءة الصفحات، ويكيبيديا، الطقس، العملات، الحاسبة، مكتبة الأكواد، والملاحظات',
            ),
            value: _toolsEnabled,
            onChanged: (v) => setState(() => _toolsEnabled = v),
          ),
          if (_toolsEnabled)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('التبديل التلقائي عند عدم دعم الأدوات'),
              subtitle: const Text(
                'إعادة المحاولة تلقائياً بالوضع النصي إذا كان النموذج لا يدعم Function Calling',
              ),
              value: _autoFallback,
              onChanged: (v) => setState(() => _autoFallback = v),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('بث الرد مباشرة أثناء التوليد'),
            subtitle: const Text(
              'عرض الرد حرفاً بحرف أثناء توليده بدلاً من انتظاره كاملاً، مع رجوع تلقائي إذا لم يدعمه المزود',
            ),
            value: _streamResponses,
            onChanged: (v) => setState(() => _streamResponses = v),
          ),
          if (_toolsEnabled) ...[
            const SizedBox(height: 4),
            TextField(
              controller: _codeRunnerUrlCtrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'خادم تنفيذ الكود (اختياري - متوافق مع Piston)',
                hintText: 'مثال: http://192.168.1.10:2000',
                helperText:
                    'اتركه فارغاً لاستخدام الخدمة المدمجة المجانية (Wandbox) لأكثر من 30 لغة. أدخل عنوان خادم Piston خاصتك لدعم 300+ لغة.',
                helperMaxLines: 3,
                border: OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('درجة التنوع والإبداع (Temperature)',
                  style: theme.textTheme.bodyMedium),
              Text(
                _temperature.toStringAsFixed(1),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Slider(
            value: _temperature,
            min: 0.0,
            max: 1.5,
            divisions: 15,
            label: _temperature.toStringAsFixed(1),
            onChanged: (v) => setState(() => _temperature = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _customPromptCtrl,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'تعليمات إضافية مخصصة (اختياري)',
              hintText: 'أضف قواعد أسلوب أو تعليمات خاصة يتبعها الوكيل في كل رد...',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelPickerSheet extends StatefulWidget {
  final List<String> models;
  final String currentModel;

  const _ModelPickerSheet({
    required this.models,
    required this.currentModel,
  });

  @override
  State<_ModelPickerSheet> createState() => _ModelPickerSheetState();
}

class _ModelPickerSheetState extends State<_ModelPickerSheet> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final filtered = _filter.isEmpty
        ? widget.models
        : widget.models
            .where((m) => m.toLowerCase().contains(_filter.toLowerCase()))
            .toList();

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.7,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              onChanged: (v) => setState(() => _filter = v.trim()),
              decoration: InputDecoration(
                hintText: 'ابحث في ${widget.models.length} نموذج...',
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: filtered.length,
              itemBuilder: (ctx, i) {
                final id = filtered[i];
                final isCurrent = id == widget.currentModel;
                return ListTile(
                  title: Text(
                    id,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.right,
                  ),
                  trailing: isCurrent
                      ? Icon(
                          Icons.check_circle,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(context).pop(id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
