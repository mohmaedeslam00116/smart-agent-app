part of '../main.dart';
// نظام المبارزات والبطولة القارية

extension Duels on _State {
  Future<void> tournament() async {
    await showDialog(context: context, barrierDismissible: false, builder: (ctx)=>AlertDialog(
      backgroundColor: panel, title: const Text('🏆 بطولة التصنيف القارية', style: TextStyle(color: gold)),
      content: const Text('تقام بطولة الفنون القتالية هذا العام! كل القارة تشاهد. ثلاث مباريات حتى اللقب.',
        style: TextStyle(color: paper, height: 1.8)),
      actions: [TextButton(onPressed: ()=>Navigator.pop(ctx), child: const Text('إلى الساحة!'))]));
    for (var round=1; round<=3; round++) {
      final won = await duel(50 + round*45 + life.realm*35, tournamentRound: round);
      if (!won) { life.log.add('خرج من بطولة التصنيف القارية في الجولة $round.'); await save(); return; }
    }
    life.s['fame']=life.s['fame']!+35; life.s['wealth']=life.s['wealth']!+250;
    life.log.add('🏆 بطل بطولة التصنيف القارية!');
    await save();
  }
  // مبارزة تُقرأ لا تُرمى: راقب إشارة الخصم واختر الرد الصحيح. أول من يصل 5 نقاط.
  Future<bool> duel(int oppPower, {int tournamentRound = 0}) async {
    life.duels++;
    var my = 0, opp = 0, streak = 0;
    final tells = [
      ('كتفه الأيمن يهبط… ضربة قاطعة قادمة!', 'صدّ', '🛡️ صدّ'),
      ('قدماه تتباعدان… كنسة أرضية!', 'تفادَ', '💨 تفادَ'),
      ('نَفَسه يعمق… طعنة مستقيمة!', 'هجوم مضاد', '⚔️ هجوم مضاد'),
    ];
    while (my < 5 && opp < 5) {
      final tell = tells[rng.nextInt(tells.length)];
      final pick = await showDialog<String>(context: context, barrierDismissible: false, builder: (ctx)=>AlertDialog(
        backgroundColor: panel,
        title: Text(tournamentRound>0?'🏆 البطولة — جولة $tournamentRound':'🥋 مبارزة', style: const TextStyle(color: gold)),
        content: Text('سجل قراءاتك الصحيحة في حياتك: ${life.flags.where((f)=>f.startsWith('tell:')).length}\nالنقاط: أنت $my — الخصم $opp${streak>=2?'  🔥 كومبو ×$streak':''}\n\n👁️ ${tell.$1}',
          style: const TextStyle(color: paper, fontSize: 16, height: 1.8)),
        actions: [
          for (final t in tells)
            TextButton(onPressed: ()=>Navigator.pop(ctx, t.$2), child: Text(t.$3)),
        ]));
      final powerEdge = life.power() - oppPower;
      if (pick == tell.$2 && powerEdge < -90 && rng.nextDouble() < 0.35) {
        opp++; // خصم أقوى بكثير يكسر حتى القراءة الصحيحة أحيانًا
      } else if (pick == tell.$2) {
        streak++; life.flags.add('tell:${tell.$2}:${life.age}:$my');
        my += (powerEdge > 60 ? 2 : 1) + (streak >= 3 ? 1 : 0); // كومبو القراءات الصحيحة
      } else if (powerEdge > 90 && rng.nextDouble() < 0.6) {
        my++; // Realm أعلى يصد حتى القراءة الخاطئة
      } else {
        opp++; streak = 0;
      }
    }
    final won = my >= 5;
    if (!reduceHaptics) { if (won) HapticFeedback.heavyImpact(); else HapticFeedback.mediumImpact(); }
    if (won) { life.wins++; life.s['fame']=life.s['fame']!+4; life.s['sword']=life.s['sword']!+1; }
    else life.s['health']=life.s['health']!-rnd(4,12);
    if (mounted) {
      await showDialog(context: context, builder: (ctx)=>AlertDialog(
        backgroundColor: panel,
        title: Text(won?'🏆 انتصار!':'💀 هزيمة', style: TextStyle(color: won?gold:const Color(0xFFFF5D5D))),
        content: Text(won?'قرأت خصمك ككتاب مفتوح. النقاط $my-$opp.':'خصمك قرأك أسرع. النقاط $my-$opp. درس قاسٍ لكنه درس.',
          style: const TextStyle(color: paper, height: 1.8)),
        actions: [TextButton(onPressed: ()=>Navigator.pop(ctx), child: const Text('حسنًا'))]));
    }
    await save();
    return won;
  }
}
