part of '../main.dart';
// ذكاء اصطناعي مخصص (بلا LLM): وكلاء بشخصيات وأهداف وذاكرة،
// طوائف تتحارب وتتحالف، اقتصاد يتحرك، شائعات تنتشر، مهام تولد من العالم
extension WorldAi on _State {
  // شخصيات الوكلاء: طموح/وفاء/جشع/انتقام (ثابتة لكل شخصية)
  static const traits = {
    'friend': (2, 9, 2, 1), 'rival': (9, 3, 4, 8), 'master': (3, 8, 1, 1),
    'love': (6, 7, 2, 3), 'enemy': (8, 1, 6, 10), 'merchant': (7, 4, 10, 4),
  };
  // محاكاة سنة كاملة للعالم — تُستدعى كل عام وتعيد أخبارًا حية
  List<String> simulateWorldYear() {
    final news = <String>[];
    // 1) الطوائف: الأقوى يهاجم الأضعف أحيانًا، والضعيفة تتحالف
    final order = List.generate(sectNames.length, (i) => i)
      ..sort((a, b) => sectPower[b].compareTo(sectPower[a]));
    if (rng.nextDouble() < 0.35) {
      final atk = order[rng.nextInt(3)], def = order[order.length - 1 - rng.nextInt(3)];
      final loot = rnd(5, 18);
      sectPower[atk] = (sectPower[atk] + loot ~/ 2).clamp(5, 140);
      sectPower[def] = (sectPower[def] - loot).clamp(5, 140);
      news.add('⚔️ ${sectNames[atk]} غزت ${sectNames[def]} ونهبت مواردها!');
      if (life.sect == sectNames[def]) {
        life.s['health']=life.s['health']!-rnd(3,10);
        news.add('🔥 طائفتك تحت الهجوم! جُرحت في الدفاع عنها.');
      }
      if (life.sect == sectNames[atk]) {
        life.s['wealth']=life.s['wealth']!+rnd(20,60); life.s['fame']=life.s['fame']!+3;
        news.add('🏆 طائفتك انتصرت، ونصيبك من الغنائم وصلك.');
      }
    }
    if (sectPower[order.last] < 25 && rng.nextDouble() < 0.5) {
      news.add('🤝 ${sectNames[order.last]} تحالفت مع ${sectNames[order[order.length-2]]} للنجاة.');
      sectPower[order.last] += 12;
    }
    if (sectPower[order.last] <= 8) {
      news.add('💀 انهارت ${sectNames[order.last]} وتفرق تلاميذها في القارة!');
      sectPower[order.last] = rnd(35, 55); // طائفة جديدة تولد من الرماد
    }
    // 2) الاقتصاد: أسعار الأعشاب والحبوب تتقلب، وتؤثر على عملك وخيميائك
    final market = rng.nextDouble();
    if (market > 0.8) { news.add('📈 أسعار الأعشاب الروحية انفجرت! الخيميائيون أثرياء هذا العام.'); if (life.alchemyLvl > 0) life.s['wealth']=life.s['wealth']!+life.alchemyLvl*15; }
    else if (market < 0.15) { news.add('📉 مجاعة في ${regions[rng.nextInt(regions.length)]}، الأسعار نار والفقراء يصرخون.'); if (life.s['wealth']!>200) news.add('الناس ينظرون لثروتك… بعضهم يطلب، وبعضهم يخطط.'); }
    // 3) الوكلاء يتصرفون حسب شخصيتهم وعلاقتهم بك
    for (final npc in npcs) {
      final t = traits[npc.id]!; final rel = relOf(npc.id);
      final drive = rng.nextInt(10);
      if (drive < t.$4 && rel < -25) {
        news.add('🗡️ ${npc.name} يخطط ضدك في الخفاء… سمعتَ همسًا.');
        if (rng.nextDouble() < 0.4) { life.s['health']=life.s['health']!-rnd(4,12); news.add('تعرضت لكمين! نجوت بجروح.'); }
      } else if (drive < t.$2 && rel > 30 && rng.nextDouble() < 0.5) {
        life.herbs += 2; news.add('🎁 ${npc.name} أرسل لك أعشابًا روحية هدية.');
      } else if (drive < t.$1 && rng.nextDouble() < 0.3) {
        news.add('🌟 ${npc.name} حقق إنجازًا كبيرًا هذا العام، واسمه يعلو في القارة.');
      }
    }
    // مصارف: معيشة وضرائب تتناسب مع ثروتك ومكانتك
    final upkeep = 5 + life.s['wealth']! ~/ 50 + life.realm * 3;
    if (life.age >= 16 && life.s['wealth']! > upkeep) {
      life.s['wealth'] = life.s['wealth']! - upkeep;
      if (upkeep > 40) news.add('🧾 مصاريف معيشة وضرائب هذا العام: $upkeep فضية.');
    }
    // انتباه الحاصد: كلما علت شهرتك وقوتك، اقترب الفرز
    final attention = life.s['fame']! + life.realm * 25;
    if (attention > 120 && rng.nextDouble() < 0.3) {
      news.add('👁️ انتباه الحاصد عليك مرتفع ($attention)! مبعوثون يراقبونك من بعيد.');
      if (rng.nextDouble() < 0.35) { life.s['health']=life.s['health']!-rnd(5,15); news.add('نجوت من محاولة فرز بصعوبة!'); }
    }
    // 4) شائعات عنك حسب شهرتك وكارماك
    if (life.s['fame']! > 50 && rng.nextDouble() < 0.4) {
      news.add('🗣️ شائعة: «${life.name} ${life.s['karma']!>0?'قديس ينقذ القرى':'شيطان لا يرحم'}» — الناس يبنون أسطورتك بأنفسهم.');
    }
    // 5) مهمة ديناميكية من حالة العالم
    if (rng.nextDouble() < 0.3 && life.age >= 14) {
      final weak = sectNames[order.last];
      news.add('📜 مهمة: $weak الضعيفة تطلب مرتزقة للدفاع عنها مقابل مكافأة. (اختر تركيز الطائفة العام القادم للمشاركة)');
      life.flags.add('quest:defend');
    }
    return news;
  }
}
