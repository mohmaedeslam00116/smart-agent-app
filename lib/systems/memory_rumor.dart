part of '../main.dart';
// ذاكرة وشائعات: أفعالك تنتشر بين الشخصيات بثقة تتناقص، وتعود إليك عواقب
extension MemoryRumor on _State {
  // يُستدعى عند فعل كبير: ينشر ذكرى بين الشخصيات
  void spreadMemory(String what, int valence) {
    for (final npc in npcs) {
      if (rng.nextDouble() < 0.6) {
        final trust = (relOf(npc.id).abs() / 100).clamp(0.1, 1.0);
        addRel(npc.id, (valence * trust).round());
      }
    }
    life.flags.add('memory:$what');
  }
  List<String> rumorYear() {
    final news = <String>[];
    // شائعة قديمة تعود بشكل مشوه
    final memories = life.flags.where((f) => f.startsWith('memory:')).toList();
    if (memories.isNotEmpty && rng.nextDouble() < 0.25) {
      final m = memories[rng.nextInt(memories.length)].substring(7);
      news.add('🗣️ شائعة مشوهة عنك تنتشر: «سمعت أن ${life.name} $m… بل وأكثر!»');
      life.s['fame']=life.s['fame']!+rnd(1,4);
    }
    // شخصيتان تتحدثان عنك معًا: علاقتاهما تتقاربان
    if (rng.nextDouble() < 0.3) {
      final a = npcs[rng.nextInt(npcs.length)], b = npcs[rng.nextInt(npcs.length)];
      if (a.id != b.id) {
        final avg = (relOf(a.id) + relOf(b.id)) ~/ 2;
        life.rel[a.id] = avg; life.rel[b.id] = avg;
        news.add('💬 ${a.name} و${b.name} تحدثا عنك طويلًا هذا العام.');
      }
    }
    return news;
  }
}
