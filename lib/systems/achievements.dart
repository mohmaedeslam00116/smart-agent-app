part of '../main.dart';
// إنجازات دائمة عبر الحيوات + تحدٍّ أسبوعي ببذرة (بحث BitLife: خزانة جوائز لا تُصفَّر)
extension Achievements on _State {
  static const allAchievements = {
    'age80': '🏅 عاش 80 عامًا', 'age100': '🏅 قرن كامل', 'rich': '💰 ثري القارة (1000)',
    'famous': '🌟 أسطورة حية (شهرة 100)', 'realm5': '⚡ تحول الروح', 'realm8': '👑 إمبراطور خالد',
    'wins10': '🥋 عشرة انتصارات', 'children3': '👨‍👩‍👧‍👦 رب عائلة', 'sect_founder': '🏯 مؤسس طائفة',
    'alchemy5': '🔥 خيميائي عظيم', 'beast9': '🐾 وحش أسطوري', 'art9': '🌌 فن مكتمل',
    'karma50': '😇 قديس', 'karma_50': '😈 شيطان', 'rank_s': '🎖️ تصنيف S فأعلى',
    'dao': '🌀 أدرك قانونًا', 'weapon': '🗡️ سلاح روحي', 'invasion': '🌀 نجا من الغزو',
  };
  List<String> checkAchievements() {
    final got = <String>[];
    void unlock(String id, bool cond) {
      if (cond && !metaAchievements.contains(id)) { metaAchievements.add(id); got.add(allAchievements[id]!); }
    }
    unlock('age80', life.age >= 80); unlock('age100', life.age >= 100);
    unlock('rich', life.s['wealth']! >= 1000); unlock('famous', life.s['fame']! >= 100);
    unlock('realm5', life.realm >= 5); unlock('realm8', life.realm >= 8);
    unlock('wins10', life.wins >= 10); unlock('children3', life.children >= 3);
    unlock('sect_founder', life.ownSect == 1); unlock('alchemy5', life.alchemyLvl >= 5);
    unlock('beast9', life.beastLvl >= 9); unlock('art9', life.artForms >= 9);
    unlock('karma50', life.s['karma']! >= 50); unlock('karma_50', life.s['karma']! <= -50);
    unlock('rank_s', ['S','SS','SSS'].contains(life.rank));
    unlock('dao', life.dao.isNotEmpty); unlock('weapon', life.weapon.isNotEmpty);
    unlock('invasion', life.flags.contains('invasion'));
    return got;
  }
  String weeklyChallenge() {
    final week = DateTime.now().difference(DateTime(2026)).inDays ~/ 7;
    final goals = ['صل لعمر 60 دون زواج','اجمع 500 فضية قبل عمر 30','افز بـ5 مبارزات في حياة واحدة',
      'روّض وحشًا ودرّبه للمستوى 5','اصقل 3 حبوب اختراق','أسس طائفتك الخاصة',
      'عش حياة كارما سالبة كاملة','صل Realm النواة الذهبية قبل عمر 40'];
    return goals[week % goals.length];
  }
}
