part of '../main.dart';
// شخصيات مسماة ثابتة تتذكر أفعالك عبر السنوات (مهارة dialogue-systems:
// متغيرات خارج الواجهة، حالة سردية تقرأها الأحداث اللاحقة)
class Npc {
  final String id, name, role, emoji;
  const Npc(this.id, this.name, this.role, this.emoji);
}
const npcs = [
  Npc('friend', 'تشين يو', 'صديق الطفولة', '🧑'),
  Npc('rival', 'لي فنغ', 'المنافس الأبدي', '🥋'),
  Npc('master', 'الشيخ مو', 'المعلم', '👴'),
  Npc('love', 'يويه تشينغ', 'ابنة عشيرة اللوتس', '👸'),
  Npc('enemy', 'الظل الأحمر', 'قاتل غامض', '🗡️'),
  Npc('merchant', 'التاجر هو', 'صاحب دار المزادات', '💰'),
];
extension Characters on _State {
  int relOf(String id) => life.rel[id] ?? 0;
  void addRel(String id, int n) => life.rel[id] = (life.rel[id] ?? 0) + n;
  // حدث شخصية سنوي محتمل حسب العلاقة والعمر
  Future<bool> characterEvent() async {
    if (life.age < 6 || rng.nextDouble() > 0.4) return false;
    final npc = npcs[rng.nextInt(npcs.length)];
    final rel = relOf(npc.id);
    final scenes = <(String, List<Ch>)>[
      ('${npc.emoji} ${npc.name} (${npc.role}) يزورك. علاقتكما: $rel. ${rel > 20 ? 'يبتسم كأخ.' : rel < -20 ? 'عيناه باردتان كالثلج.' : 'يقيّمك بصمت.'}', [
        Ch('اقضِ اليوم معه', {'charm': 2}, 'يوم لا يُنسى. العلاقة تقوى.'),
        Ch('اطلب مساعدته في التدريب', {'inner': 3}, 'نصيحة واحدة اختصرت شهورًا.'),
        Ch('تجاهله', {}, 'مضى دون كلمة. بعض الجسور تُحرق بالصمت.'),
        if (rel < -20) Ch('اعتذر بصدق', {'karma': 3}, 'صمت طويل… ثم إيماءة. الجرح يلتئم ببطء.'),
        Ch('أهدِه شيئًا يحبه', {'wealth': -30, 'charm': 2}, 'عيناه لمعتا. سيتذكر هذه الهدية.'),
      ]),
      ('${npc.emoji} ${npc.name} في ورطة ويطلب عونك سرًا.', [
        Ch('ساعده مهما كلف', {'karma': 4, 'health': -5}, 'لن ينسى هذا أبدًا.'),
        Ch('ساعده مقابل ثمن', {'wealth': 50}, 'دفع… لكن نظراته تغيرت.'),
        Ch('ارفض', {'karma': -2}, 'أغلقت الباب. سيتذكر.'),
      ]),
    ];
    final scene = scenes[rng.nextInt(scenes.length)];
    setState(() { eventTitle = 'لقاء: ${npc.name}'; eventText = scene.$1; eventChoices = scene.$2; resultText = ''; });
    // نعدّل العلاقة عند الاختيار عبر غلاف
    pendingNpc = npc.id;
    return true;
  }
}
