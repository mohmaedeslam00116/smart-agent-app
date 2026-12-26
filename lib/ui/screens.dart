part of '../main.dart';
// كل الشاشات: العنوان، الحياة، الشخصية، الطائفة، العالم، السجل

extension Ui on _State {
  Widget chip(String t) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: panel, border: Border.all(color: borderC), borderRadius: BorderRadius.circular(999)),
    child: Text(t, style: const TextStyle(color: paper, fontSize: 12.5)));
  Widget bigBtn(String t, VoidCallback? fn, {bool primary=false}) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: SizedBox(width: double.infinity, child: ElevatedButton(onPressed: fn,
      style: ElevatedButton.styleFrom(backgroundColor: primary?gold:panel,
        foregroundColor: primary?const Color(0xFF1C1405):paper,
        side: BorderSide(color: primary?gold:borderC),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      child: Align(alignment: Alignment.centerRight, child: Text(t, style: const TextStyle(fontSize: 16, height: 1.5))))));

  Widget buildUi(BuildContext context) {
    if (!started) return titleScreen();
    final pages = [lifePage(), characterPage(), sectPage(), worldPage(), logPage()];
    return Scaffold(
      appBar: AppBar(backgroundColor: ink, elevation: 0,
        title: Text('${life.name} — عمر ${life.age} — ${realms[life.realm]}', style: const TextStyle(color: gold, fontSize: 16))),
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: BottomNavigationBar(currentIndex: tab, onTap: (i)=>setState(()=>tab=i),
        backgroundColor: const Color(0xFF0D1420), selectedItemColor: gold, unselectedItemColor: muted,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.auto_stories), label: 'الحياة'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'الشخصية'),
          BottomNavigationBarItem(icon: Icon(Icons.temple_buddhist), label: 'الطائفة'),
          BottomNavigationBarItem(icon: Icon(Icons.public), label: 'العالم'),
          BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: 'السجل'),
        ]),
    );
  }
  Widget titleScreen() => Scaffold(body: Container(
    decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0,-0.4), radius: 1.2,
      colors: [Color(0xFF24365E), Color(0xFF0A1020), Color(0xFF04060C)])),
    padding: const EdgeInsets.all(24),
    child: Center(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('⚔️', style: TextStyle(fontSize: 54)),
      const Text('أسطورة التصنيف', style: TextStyle(fontSize: 46, color: gold, fontWeight: FontWeight.bold)),
      const Text('كل حياة… مصيرك أنت', style: TextStyle(color: Color(0xFFC9D4EA), fontSize: 17)),
      const SizedBox(height: 12),
      const Text('تولد في عالم الفنون القتالية: يتيم معبد، وريث عشيرة عظمى، ابن قرية حدودية، وريث دار مزادات… أو شيء أغرب.\nتدرّب، انضم لطائفة أو أسس طائفتك، تزوج، ادخل البلاط، اصنع فنك الخاص،\nثم مت… وولد من جديد وروحك تتذكر.',
        textAlign: TextAlign.center, style: TextStyle(color: muted, height: 1.9, fontSize: 15)),
      const SizedBox(height: 14),
      chip('☯️ كارما الروح: $metaKarma — حيوات سابقة: $lives'),
      if (metaRibbons.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: chip(metaRibbons.join('  '))),
      const SizedBox(height: 16),
      SizedBox(width: 330, child: TextField(controller: nameCtrl, maxLength: 16, textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 18),
        decoration: InputDecoration(hintText: 'اسمك في هذه الحياة…', hintStyle: const TextStyle(color: muted),
          filled: true, fillColor: const Color(0xFF0D1526),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: borderC))))),
      const SizedBox(height: 10),
      if (!choosingOrigin) ...[
        bigBtn('🌅 حياة جديدة — اختر مولدك', ()=>setState(()=>choosingOrigin=true), primary: true),
        bigBtn('▶️ أكمل حياتك الحالية', continueLife),
      ] else ...[
        bigBtn('🗑️ قمامة تصنيف F — بداية من الصفر', ()=>newLife('قمامة تصنيف F', {'mind':8,'inner':8})),
        bigBtn('👑 وريث عشيرة عظمى — قدرة وشهرة', ()=>newLife('وريث عشيرة عظمى', {'sword':12,'fame':10,'wealth':40})),
        bigBtn('🌾 ابن قرية حدودية — سرعة وحظ', ()=>newLife('ابن قرية حدودية', {'light':12,'luck':10})),
        bigBtn('🏪 وريث دار مزادات — ثروة وكاريزما', ()=>newLife('وريث دار مزادات', {'wealth':150,'charm':10,'mind':5})),
        bigBtn('🩸 سلالة شيطانية مخفية — قوة مظلمة', ()=>newLife('سلالة شيطانية مخفية', {'inner':12,'fist':10,'karma':-10})),
        bigBtn('🐲 دم تنين نائم — جسد وصحة', ()=>newLife('دم تنين نائم', {'body':12,'health':25})),
        bigBtn('🦊 وحش روحي: ثعلب تسعة ذيول (كارما 30)', metaKarma>=30?(){metaKarma-=30;newLife('وحش أسطوري',{'inner':20,'light':15,'charm':15},beast:'ثعلب تسعة ذيول');}:null),
        bigBtn('🐉 تنين فراغ صغير (كارما 50)', metaKarma>=50?(){metaKarma-=50;newLife('وحش أسطوري',{'inner':30,'body':20},beast:'تنين فراغ');}:null),
        bigBtn('✨ مولد بنظام أسطوري مضمون (كارما 40)', metaKarma>=40?(){metaKarma-=40;newLife('مولد مبارك',{'luck':15},system:'نظام النسخ الأسطوري');}:null),
      ],
    ])))));
  Widget lifePage() => SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SceneHeader(caption: '📍 ${regions[life.region]} — عمر ${life.age}'),
      const SizedBox(height: 12),
      Wrap(spacing: 6, runSpacing: 6, children: [
        chip('🎖️ تصنيف ${life.rank}'), chip('❤️ ${life.s['health']}'), chip('☯️ طاقة ${life.s['inner']}'), chip('⚔️ قوة ${life.power()}'),
        chip('🪙 ${life.s['wealth']}'), chip('🏆 ${life.s['fame']}'), chip('📍 ${regions[life.region]}'),
        if (life.system.isNotEmpty) chip('✨ ${life.system}'),
        if (life.dao.isNotEmpty) chip('🌀 ${life.dao}'),
      ]),
      const SizedBox(height: 14),
      OrnateCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(eventTitle, style: const TextStyle(color: gold, fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text(eventText, style: const TextStyle(color: paper, fontSize: 17, height: 1.9)),
          if (resultText.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12),
            child: Text(resultText, style: const TextStyle(color: Color(0xFF3DDC97), fontSize: 16, height: 1.8))),
        ])),
      const SizedBox(height: 14),
      if (dead) ...[
                bigBtn('📋 انسخ بطاقة حياتك للمشاركة', () {
          Clipboard.setData(ClipboardData(text:
            '⚔️ أسطورة التصنيف\n${life.name} — مات عن ${life.age} عامًا\nRealm: ${realms[life.realm]} | تصنيف: ${life.rank}\nالأشرطة: ${life.ribbons.join('، ')}\nحيواتي: $lives | كارما: $metaKarma'));
        }),
        bigBtn('🌅 ولادة جديدة — روحك تتذكر', ()=>setState((){started=false;choosingOrigin=true;}), primary: true),
        if (life.children>0) bigBtn('👶 أكمل كوارثك (ابنك يرث فنك ومشروعك)', (){
          final heir = Life(); heir.name='ابن ${life.name}'; heir.origin='وريث أسطورة';
          heir.s['sword']=life.s['sword']!~/2; heir.s['wealth']=life.s['wealth']!~/2;
          heir.artForms=life.artForms; heir.business=life.business; heir.sect=life.sect; heir.weapon=life.weapon; heir.beast=life.beast; heir.beastLvl=life.beastLvl; heir.root=life.root; heir.bloodline=life.bloodline; heir.s['fame']=life.s['fame']!~/3;
          life=heir; setState(()=>dead=false); save(); showYear();
        }),
      ] else if (awaitingYear) ...[
        bigBtn('🧘 زراعة التشي', ()=>doYear('inner')),
        bigBtn('⚡ تدريب القدرة الخارقة', ()=>doYear('sword')),
        bigBtn('🌱 تنقية الجذر الروحي', ()=>doYear('fist')),
        bigBtn('💨 تدريب السرعة والطيران', ()=>doYear('light')),
        bigBtn('📚 دراسة وقراءة', ()=>doYear('study')),
        bigBtn('💼 عمل وكسب مال', ()=>doYear('work')),
        bigBtn('❤️ حياة اجتماعية وعائلة', ()=>doYear('social')),
        bigBtn('🧭 سفر لمنطقة جديدة', ()=>doYear('travel')),
        bigBtn('🏯 طائفة / تلاميذ', ()=>doYear('sect')),
        bigBtn('🌌 تطوير فنك الخاص (شكل ${life.artForms}/9)', ()=>doYear('art')),
        bigBtn('🌀 تأمل في قوانين الطبيعة', ()=>doYear('dao')),
        bigBtn('🔥 خيمياء وصقل حبوب (أعشاب ${life.herbs})', ()=>doYear('alchemy')),
        bigBtn(life.pills>0?'💊 ابتلع حبة اختراق (${life.pills})':'🔒 حبة اختراق — اصقل بالخيمياء أولًا', life.pills>0?()=>doYear('pill'):null),
        bigBtn('🐾 وحش روحي${life.beast.isEmpty?'':' — ${life.beast} Lv${life.beastLvl}'}', ()=>doYear('beast')),
        bigBtn('🔯 تشكيلات (Lv${life.formationLvl})', ()=>doYear('formation')),
        bigBtn('🛌 راحة وعلاج', ()=>doYear('rest')),
        bigBtn('🥋 مبارزة ودية (اقرأ خصمك)', ()=>duel(rnd(30,60)+life.realm*40)),
      ] else if (eventChoices.isNotEmpty)
        for (final c in eventChoices) bigBtn(c.t, ()=>pickChoice(c))
      else
        bigBtn('⏭️ العام التالي', nextYear, primary: true),
    ]));
  Widget characterPage() => ListView(padding: const EdgeInsets.all(16), children: [
    Text('🏆 الإنجازات: ${metaAchievements.length}/${Achievements.allAchievements.length} — تحدي الأسبوع: ${weeklyChallenge()}',
      style: const TextStyle(color: gold, height: 1.7)),
    Text('⚡ احتمال نجاح الاختراق القادم: ${((0.75 + life.formationLvl*0.02 - life.toxicity*0.03 + (life.s['karma']!>30?0.08:life.s['karma']!<-30?-0.15:0))*100).round()}% (تشكيلات +، سمّية حبوب −، كارما ±)',
      style: const TextStyle(color: muted, height: 1.7)),
    const SizedBox(height: 8),
    SwitchListTile(title: const Text('تقليل الاهتزاز والصوت', style: TextStyle(color: paper)),
      value: reduceHaptics, activeColor: gold,
      onChanged: (v) => setState(() => reduceHaptics = v)),
    Text('${life.name} — ${life.origin}', style: const TextStyle(color: gold, fontSize: 20, fontWeight: FontWeight.bold)),
    const SizedBox(height: 6),
    Text('الجذر: ${life.root} — السلالة: ${life.bloodline}${life.weapon.isEmpty?'':' — سلاح: ${life.weapon}'}\nRealm: ${realms[life.realm]} — قوة قتالية: ${life.power()} — مبارزات: ${life.wins}/${life.duels}',
      style: const TextStyle(color: muted)),
    const SizedBox(height: 14),
    for (final e in statNames.entries) Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [
      SizedBox(width: 120, child: Text(e.value, style: const TextStyle(color: paper))),
      Expanded(child: LinearProgressIndicator(value: (life.s[e.key]!/150).clamp(0.0,1.0),
        backgroundColor: const Color(0xFF1A2438), color: gold, minHeight: 10, borderRadius: BorderRadius.circular(99))),
      SizedBox(width: 52, child: Text('${life.s[e.key]}', textAlign: TextAlign.left, style: const TextStyle(color: muted))),
    ])),
    const SizedBox(height: 10),
    Text('الشريك: ${life.spouse.isEmpty?'—':life.spouse} — الأبناء: ${life.children}\nالمشروع: ${life.business.isEmpty?'—':life.business} — المنصب الإمبراطوري: ${life.office}\nالفن الخاص: ${life.artForms}/9 أشكال — القانون: ${life.dao.isEmpty?'لم يُفهم بعد':life.dao}\nالنظام: ${life.system.isEmpty?'—':life.system} — الهيئة: ${life.beast.isEmpty?'بشري':life.beast}',
      style: const TextStyle(color: paper, height: 1.9)),
    const SizedBox(height: 14),
    const Text('علاقاتك:', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
    for (final n in npcs) Padding(padding: const EdgeInsets.only(top: 6),
      child: Text('${n.emoji} ${n.name} (${n.role}): ${life.rel[n.id] ?? 0}',
        style: const TextStyle(color: paper))),
    const SizedBox(height: 16),
    bigBtn('🏯 أسس طائفتك الخاصة (500 فضة وشهرة 40)', (life.s['wealth']!>=500&&life.s['fame']!>=40&&life.ownSect==0)?(){
      life.s['wealth']=life.s['wealth']!-500; life.ownSect=1; life.sect=''; life.disciples=5;
      life.log.add('أسس ${life.name} طائفته الخاصة!'); save();
    }:null),
    bigBtn('📜 ادخل اختبار أكاديمية النجوم', life.age>=18?(){
      if (life.s['mind']!+rnd(0,40)>55) { life.office=min(5,life.office+1); life.s['fame']=life.s['fame']!+8; life.s['wealth']=life.s['wealth']!+60; }
      else life.s['fame']=life.s['fame']!+1;
      save();
    }:null),
  ]);
  Widget sectPage() => ListView(padding: const EdgeInsets.all(16), children: [
    Text(life.ownSect==1?'طائفتك الخاصة — ${life.disciples} تلميذًا':
      life.sect.isEmpty?'بلا طائفة — جوّال حر':'طائفة ${life.sect} — ${rankName()}',
      style: const TextStyle(color: gold, fontSize: 19, fontWeight: FontWeight.bold)),
    const SizedBox(height: 12),
    if (life.ownSect==1) bigBtn('⚔️ أعلن حرب طوائف', ()async{
      final enemySect = sectNames[rng.nextInt(sectNames.length)];
      final won = life.power()+life.disciples*3 > rnd(120,320);
      life.log.add(won?'انتصرت طائفتك على $enemySect!':'خسرت طائفتك أمام $enemySect.');
      if (won) { life.s['fame']=life.s['fame']!+15; life.s['wealth']=life.s['wealth']!+120; }
      else { life.disciples=max(0,life.disciples-rnd(2,8)); life.s['health']=life.s['health']!-12; }
      await save();
    }, primary: true),
    const Text('قوى طوائف القارة هذا العام:', style: TextStyle(color: muted)),
    const SizedBox(height: 8),
    for (var i=0;i<sectNames.length;i++) Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [
      SizedBox(width: 130, child: Text(sectNames[i], style: TextStyle(color: sectNames[i]==life.sect?gold:paper))),
      Expanded(child: LinearProgressIndicator(value: sectPower[i]/120, backgroundColor: const Color(0xFF1A2438),
        color: sectNames[i]==life.sect?gold:const Color(0xFF5B7DB8), minHeight: 9, borderRadius: BorderRadius.circular(99))),
      SizedBox(width: 40, child: Text('${sectPower[i]}', style: const TextStyle(color: muted))),
    ])),
  ]);
  Widget worldPage() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('قارات ومناطق شوان هوان', style: TextStyle(color: gold, fontSize: 19, fontWeight: FontWeight.bold)),
    const SizedBox(height: 12),
    for (var i=0;i<regions.length;i++)
      bigBtn('${i==life.region?'📍':'🧭'} ${regions[i]}${i==life.region?' — أنت هنا':''}',
        i==life.region?null:(){ life.region=i; life.log.add('سافر إلى ${regions[i]}.'); save(); }),
    const SizedBox(height: 8),
    Text('عصر العالم: ${['سلام ذهبي','توتر بين الطوائف','غزو شيطاني يلوح','مجاعة في الشمال','مهرجانات في كل مكان'][life.age%5]}\nبطولة التصنيف القارية القادمة: عمر ${life.age + (5 - life.age%5)}',
      style: const TextStyle(color: muted, height: 1.9)),
  ]);
  Widget logPage() => ListView(padding: const EdgeInsets.all(16),
    children: [for (final l in life.log.reversed) Padding(padding: const EdgeInsets.only(bottom: 10),
      child: Text(l, style: const TextStyle(color: paper, height: 1.7)))]);
}

