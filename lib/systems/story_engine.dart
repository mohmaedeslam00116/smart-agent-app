part of '../main.dart';
// محرك الفصول: خيوط متداخلة تُفتح بالعمر والRealm، فصل واحد كل عام
extension StoryEngine on _State {
  Future<bool> storyChapter() async {
    final done = life.flags.where((f) => f.startsWith('ch:')).map((f) => f.substring(3)).toSet();
    final next = chapters.where((c) => !done.contains(c.title) &&
        life.age >= c.minAge && life.realm >= c.minRealm).toList();
    if (next.isEmpty) return false;
    final c = next.first;
    life.flags.add('ch:${c.title}');
    final pick = await showDialog<Ch>(context: context, barrierDismissible: false,
      builder: (ctx) => AlertDialog(backgroundColor: panel,
        title: Text('📖 [${c.thread}] ${c.title}', style: const TextStyle(color: gold, fontSize: 17)),
        content: SingleChildScrollView(child: Text(c.text,
          style: const TextStyle(color: paper, height: 1.9, fontSize: 15.5))),
        actions: [for (final ch in c.choices)
          TextButton(onPressed: () => Navigator.pop(ctx, ch), child: Text(ch.t))]));
    if (pick != null) {
      applyFx(pick.fx);
      life.log.add('عمر ${life.age} — فصل «${c.title}»: ${pick.o}');
      if (mounted) await showDialog(context: context, builder: (ctx) => AlertDialog(
        backgroundColor: panel, title: const Text('…', style: TextStyle(color: gold)),
        content: Text(pick.o, style: const TextStyle(color: paper, height: 1.8)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('يُتبع…'))]));
    }
    await save();
    if (life.s['health']! <= 0) { die(); return true; }
    showYear();
    return true;
  }
}
