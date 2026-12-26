import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models.dart';
import 'storage.dart';

class NotesScreen extends StatefulWidget {
  final List<AgentNote> notes;
  final Future<void> Function(List<AgentNote> updated) onUpdateNotes;

  const NotesScreen({
    super.key,
    required this.notes,
    required this.onUpdateNotes,
  });

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  String _query = '';

  String _formatDate(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final p = dt.hour >= 12 ? 'م' : 'ص';
    return '${dt.year}/${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')} • $h:$m $p';
  }

  Future<void> _openEditor({AgentNote? existing}) async {
    final result = await showDialog<(String, String)?>(
      context: context,
      builder: (ctx) => _NoteEditorDialog(
        title: existing == null ? 'ملاحظة جديدة' : 'تعديل الملاحظة',
        initialTitle: existing?.title,
        initialContent: existing?.content,
      ),
    );

    if (result == null || !mounted) return;
    final (title, content) = result;
    if (title.isEmpty && content.isEmpty) return;

    final updated = List<AgentNote>.from(widget.notes);
    if (existing == null) {
      updated.insert(
        0,
        AgentNote(
          id: AgentStorage.generateId(),
          title: title.isEmpty ? 'ملاحظة بدون عنوان' : title,
          content: content,
          updatedAt: DateTime.now(),
          source: 'user',
        ),
      );
    } else {
      final idx = updated.indexWhere((n) => n.id == existing.id);
      if (idx != -1) {
        updated[idx] = existing.copyWith(
          title: title.isEmpty ? existing.title : title,
          content: content,
          updatedAt: DateTime.now(),
        );
      }
    }
    await widget.onUpdateNotes(updated);
  }

  Future<void> _deleteNote(AgentNote note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الملاحظة'),
        content: Text('هل تريد حذف "${note.title}"؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final updated = widget.notes.where((n) => n.id != note.id).toList();
      await widget.onUpdateNotes(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _query.isEmpty
        ? widget.notes
        : widget.notes
            .where(
              (n) =>
                  n.title.toLowerCase().contains(_query.toLowerCase()) ||
                  n.content.toLowerCase().contains(_query.toLowerCase()),
            )
            .toList();

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: 'ابحث في الملاحظات...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.note_alt,
                            size: 56,
                            color: theme.colorScheme.primary.withAlpha(140),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _query.isEmpty
                                ? 'لا توجد ملاحظات محفوظة بعد'
                                : 'لا توجد نتائج مطابقة للبحث',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'يمكنك إضافة ملاحظة يدوياً أو أن تطلب من الوكيل حفظ ملخص أو مهمة لك مباشرة من المحادثة.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 84),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (ctx, i) {
                      final note = filtered[i];
                      final fromAgent = note.source == 'agent';
                      return Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _openEditor(existing: note),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        note.title,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: fromAgent
                                            ? theme.colorScheme.primaryContainer
                                            : theme.colorScheme
                                                .surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        fromAgent ? 'بواسطة الوكيل' : 'يدوي',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: fromAgent
                                              ? theme.colorScheme
                                                  .onPrimaryContainer
                                              : theme
                                                  .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (note.content.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    note.content,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Text(
                                      _formatDate(note.updatedAt),
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      tooltip: 'نسخ',
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.copy, size: 18),
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(
                                            text:
                                                '${note.title}\n\n${note.content}',
                                          ),
                                        );
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text('تم نسخ الملاحظة'),
                                            duration: Duration(seconds: 2),
                                          ),
                                        );
                                      },
                                    ),
                                    IconButton(
                                      tooltip: 'حذف',
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        Icons.delete,
                                        size: 18,
                                        color: theme.colorScheme.error,
                                      ),
                                      onPressed: () => _deleteNote(note),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add),
        label: const Text('ملاحظة جديدة'),
      ),
    );
  }
}

/// حوار تحرير الملاحظة؛ يمتلك متحكمات النص داخلياً ويتخلص منها
/// عند إزالة الحوار فقط، ما يمنع استخدامها أثناء حركة الإغلاق.
class _NoteEditorDialog extends StatefulWidget {
  final String title;
  final String? initialTitle;
  final String? initialContent;

  const _NoteEditorDialog({
    required this.title,
    this.initialTitle,
    this.initialContent,
  });

  @override
  State<_NoteEditorDialog> createState() => _NoteEditorDialogState();
}

class _NoteEditorDialogState extends State<_NoteEditorDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle ?? '');
    _contentCtrl = TextEditingController(text: widget.initialContent ?? '');
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'العنوان',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contentCtrl,
              minLines: 5,
              maxLines: 10,
              decoration: const InputDecoration(
                labelText: 'المحتوى',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            (_titleCtrl.text.trim(), _contentCtrl.text.trim()),
          ),
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
