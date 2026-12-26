import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'events.dart';

void main() => runApp(const XuanhuanApp());
final rng = Random();
int rnd(int a, int b) => a + rng.nextInt(b - a + 1);
const gold = Color(0xFFD9B45B), paper = Color(0xFFF1E7D0), muted = Color(0xFF9AA7BD);
const ink = Color(0xFF0A0E16), panel = Color(0xFF131B2A), borderC = Color(0xFF2C3A55);
const realms = ['فانٍ','تكثيف التشي','تأسيس القاعدة','النواة الذهبية','الروح الوليدة','تحول الروح','الفراغ العظيم','الخالد الأرضي','إمبراطور خالد'];
const sectNames = ['طائفة السحابة الزرقاء','قصر النار السماوية','أكاديمية النجوم','طائفة الدم','معبد اللوتس','عشيرة التنين','برج الخيمياء','طائفة الظل','قصر الجليد','اتحاد الوحوش','طائفة البرق','مدرسة الفراغ','عشيرة العنقاء','مجلس الحكماء'];
const regions = ['قارة السماء الزرقاء','أراضي الوحوش','مدينة الألف برج','جزر الخلود','صحراء الرماد','وادي الأرواح'];
const daos = ['قانون السيف','قانون الماء','قانون النار','قانون الريح','قانون الأرض','قانون الفراغ','قانون الحياة','قانون الموت','قانون الزمن','قانون النجوم'];
const statNames = {'body':'الجسد','inner':'التشي','sword':'القدرة الخارقة','fist':'الجذر الروحي','light':'السرعة','mind':'العقل','charm':'الكاريزما','luck':'الحظ','health':'الصحة','wealth':'الثروة','fame':'الشهرة','karma':'الكارما'};

class Life {
  String name = 'وو مينغ', origin = '', sect = '', spouse = '', business = '', dao = '', system = '', beast = '';
  int age = 0, realm = 0, sectRank = 0, office = 0, region = 0, children = 0, align = 0;
  int ownSect = 0, disciples = 0, artForms = 0, prison = 0, wins = 0, duels = 0;
  Map<String, int> s = {'body':10,'inner':5,'sword':5,'fist':5,'light':8,'mind':10,'charm':10,'luck':10,'health':80,'wealth':20,'fame':0,'karma':0};
  List<String> arts = [], log = [], ribbons = [];
  int power() => s['body']! + s['inner']! * 2 + max<int>(s['sword']!, s['fist']!) + s['light']! + realm * 60 + artForms * 8;
  Map<String, dynamic> toJson() => {'name':name,'origin':origin,'sect':sect,'spouse':spouse,'business':business,'dao':dao,'system':system,'beast':beast,'age':age,'realm':realm,'sectRank':sectRank,'office':office,'region':region,'children':children,'align':align,'ownSect':ownSect,'disciples':disciples,'artForms':artForms,'prison':prison,'wins':wins,'duels':duels,'s':s,'arts':arts,'log':log,'ribbons':ribbons};
  static Life fromJson(Map<String, dynamic> o) {
    final l = Life();
    l.name=o['name']??l.name; l.origin=o['origin']??''; l.sect=o['sect']??''; l.spouse=o['spouse']??'';
    l.business=o['business']??''; l.dao=o['dao']??''; l.system=o['system']??''; l.beast=o['beast']??'';
    l.age=o['age']??0; l.realm=o['realm']??0; l.sectRank=o['sectRank']??0; l.office=o['office']??0;
    l.region=o['region']??0; l.children=o['children']??0; l.align=o['align']??0; l.ownSect=o['ownSect']??0;
    l.disciples=o['disciples']??0; l.artForms=o['artForms']??0; l.prison=o['prison']??0;
    l.wins=o['wins']??0; l.duels=o['duels']??0;
    (o['s'] as Map?)?.forEach((k,v)=>l.s[k.toString()]=(v as num).toInt());
    l.arts=((o['arts'] as List?)??[]).map((e)=>e.toString()).toList();
    l.log=((o['log'] as List?)??[]).map((e)=>e.toString()).toList();
    l.ribbons=((o['ribbons'] as List?)??[]).map((e)=>e.toString()).toList();
    return l;
  }
}

class XuanhuanApp extends StatelessWidget {
  const XuanhuanApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false, title: 'أسطورة التصنيف',
    theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: ink),
    home: const Directionality(textDirection: TextDirection.rtl, child: GamePage()));
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});
  @override State<GamePage> createState() => _State();
}

class _State extends State<GamePage> {
  Life life = Life();
  bool started = false, dead = false, choosingOrigin = false;
  int tab = 0, metaKarma = 0, lives = 0;
  List<String> metaRibbons = [];
  String eventTitle = '', eventText = '', resultText = '';
  List<Ch> eventChoices = [];
  bool awaitingYear = true;
  final nameCtrl = TextEditingController();
  List<int> sectPower = List.generate(sectNames.length, (_) => rnd(30, 90));

  @override void initState() { super.initState(); loadMeta(); }
  @override Widget build(BuildContext context) => buildUi(context);
  Future<void> loadMeta() async {
    final p = await SharedPreferences.getInstance();
    setState(() { metaKarma = p.getInt('karma') ?? 0; lives = p.getInt('lives') ?? 0;
      metaRibbons = p.getStringList('ribbons') ?? []; });
  }
  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('life', jsonEncode(life.toJson()));
    await p.setInt('karma', metaKarma); await p.setInt('lives', lives);
    await p.setStringList('ribbons', metaRibbons);
    if (mounted) setState(() {});
  }
  Future<void> continueLife() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('life');
    if (raw != null) life = Life.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    setState(() { started = true; dead = false; });
    showYear();
  }
  void newLife(String origin, Map<String,int> bonus, {String beast='', String system=''}) {
    life = Life();
    life.name = nameCtrl.text.trim().isEmpty ? 'وو مينغ' : nameCtrl.text.trim();
    life.origin = origin; life.beast = beast; life.system = system;
    bonus.forEach((k,v)=>life.s[k]=(life.s[k]??0)+v);
    if (rng.nextDouble() < 0.12 && system.isEmpty) {
      life.system = ['نظام النسخ','نظام المستويات','نظام النجوم','نظام المهام'][rng.nextInt(4)];
    }
    life.log.add('وُلد ${life.name}: $origin${beast.isNotEmpty ? ' — على هيئة $beast' : ''}');
    setState(() { started = true; dead = false; choosingOrigin = false; });
    save(); showYear();
  }
  void applyFx(Map<String,int> fx) {
    fx.forEach((k,v){ life.s[k]=((life.s[k]??0)+v); });
    life.s['health']=life.s['health']!.clamp(0,130);
    life.s['wealth']=max(0,life.s['wealth']!);
  }
  void showYear() {
    setState(() {
      awaitingYear = true; eventChoices = []; resultText = '';
      eventTitle = 'عمر ${life.age} — ${regions[life.region]}';
      eventText = life.age == 0
        ? 'وُلدت في قارة شوان هوان حيث يُصنَّف البشر من F إلى SSS: $originText\nكل حياة مصيرها بيدك. اختر تركيز هذا العام.'
        : 'عام جديد في حياة ${life.name}. ${life.sect.isNotEmpty ? 'طائفتك: ${life.sect}. ' : ''}${life.spouse.isNotEmpty ? 'شريكك: ${life.spouse}. ' : ''}ماذا تفعل هذا العام؟';
    });
  }
  String get originText => life.origin;

  Future<void> doYear(String focus) async {
    if (!awaitingYear) return;
    setState(() => awaitingYear = false);
    final notes = <String>[];
    switch (focus) {
      case 'inner': life.s['inner']=life.s['inner']!+rnd(2,5); notes.add('زرعت التشي في بحر طاقتك.'); break;
      case 'sword': life.s['sword']=life.s['sword']!+rnd(2,5); life.s['body']=life.s['body']!+1; notes.add('أطلقت قدرتك الخارقة ألف مرة عند الفجر.'); break;
      case 'fist': life.s['fist']=life.s['fist']!+rnd(2,5); life.s['body']=life.s['body']!+2; notes.add('جذرك الروحي صار أنقى وأقوى.'); break;
      case 'light': life.s['light']=life.s['light']!+rnd(2,5); notes.add('تدرّبت على الطيران فوق الأسطح كظل.'); break;
      case 'study': life.s['mind']=life.s['mind']!+rnd(2,5); notes.add('قرأت كتب الحكماء والشعراء.'); break;
      case 'work': final w=rnd(15,45)+(life.business.isNotEmpty?rnd(20,70):0); life.s['wealth']=life.s['wealth']!+w; notes.add('عملت وكسبت $w قطعة فضية.${life.business.isNotEmpty?' مشروعك يزدهر.':''}'); break;
      case 'social': life.s['charm']=life.s['charm']!+rnd(1,4); if(life.spouse.isEmpty&&life.age>=18&&rng.nextDouble()<0.3){life.spouse=['مي لين','شيو يان','لين شياو','يو هان'][rng.nextInt(4)];notes.add('تزوجت ${life.spouse}!');} else if(life.spouse.isNotEmpty&&rng.nextDouble()<0.35){life.children++;notes.add('وُلد لك طفل! أبناؤك الآن ${life.children}.');} else notes.add('صنعت صداقات وذكريات.'); break;
      case 'travel': life.region=rng.nextInt(regions.length); life.s['luck']=life.s['luck']!+1; notes.add('سافرت إلى ${regions[life.region]}.'); break;
      case 'rest': life.s['health']=min(130,life.s['health']!+18); notes.add('راحة وعلاج وأكل جيد.'); break;
      case 'sect':
        if (life.sect.isEmpty && life.ownSect==0) { life.sect=sectNames[rng.nextInt(sectNames.length)]; life.sectRank=1; notes.add('انضممت إلى طائفة ${life.sect} تلميذًا خارجيًا.'); }
        else if (life.ownSect==1) { life.disciples+=rnd(1,6); life.s['fame']=life.s['fame']!+3; notes.add('درّبت تلاميذ طائفتك الخاصة (${life.disciples} تلميذًا).'); }
        else { life.sectRank=min(6,life.sectRank+(rng.nextDouble()<0.45?1:0)); life.s['inner']=life.s['inner']!+2; notes.add('واجبات الطائفة وتدريب مع الشيوخ. رتبتك: ${rankName()}'); }
        break;
      case 'art':
        if (life.artForms<9) { life.artForms++; notes.add('طوّرت فنك الخاص: الشكل ${life.artForms} من 9.'); }
        else notes.add('فنك الخاص اكتمل بتسعة أشكال. صار أسطورة تُروى.');
        break;
      case 'dao':
        if (life.dao.isEmpty && life.innerTotal>60 && rng.nextDouble()<0.5) { life.dao=daos[rng.nextInt(daos.length)]; notes.add('⚡ أدركت ${life.dao}!'); }
        else { life.s['mind']=life.s['mind']!+2; life.s['inner']=life.s['inner']!+2; notes.add('تأملت في قوانين السماء دون أن يفتح بابه بعد.'); }
        break;
    }
    if (life.system.isNotEmpty) { life.s['inner']=life.s['inner']!+1; notes.add('【${life.system}】 مهمة مكتملة: +طاقة.'); }
    // اختراق Realm
    final need = 40 + life.realm*55;
    if (life.s['inner']! >= need && life.realm < realms.length-1 && life.age>=8) {
      if (rng.nextDouble() < 0.75) { life.realm++; life.s['health']=min(130,life.s['health']!+25); notes.add('🌩️ اختراق! صرت في Realm «${realms[life.realm]}».'); }
      else { life.s['health']=life.s['health']!-15; notes.add('🌩️ فشل الاختراق وجرح طاقتك.'); }
    }
    // عالم حي: قوى الطوائف تتحرك
    for (var i=0;i<sectPower.length;i++) sectPower[i]=(sectPower[i]+rnd(-6,6)).clamp(5,120);
    if (rng.nextDouble()<0.18) notes.add('📰 ${sectNames[rng.nextInt(sectNames.length)]} ${['ازدهرت هذا العام','خسرت حربًا صغيرة','ضربها وباء','أقامت مهرجانًا عظيمًا'][rng.nextInt(4)]}.');
    life.log.add('عمر ${life.age}: ${notes.join(' ')}');
    await save();
    // بطولة كل 5 سنوات
    if (life.age>=16 && life.age%5==0) { await tournament(); }
    // حدث عشوائي
    final pool = events.where((e)=>life.age>=e.a&&life.age<=e.b&&
      (e.g=='any'||(e.g=='nosect'&&life.sect.isEmpty)||(e.g=='family'&&life.spouse.isNotEmpty))).toList();
    final ev = pool[rng.nextInt(pool.length)];
    setState(() { eventTitle=ev.t; eventText='${notes.join('\n')}\n\n${ev.x}'; eventChoices=ev.c; resultText=''; });
  }
  String rankName() => ['بلا رتبة','تلميذ خارجي','تلميذ داخلي','تلميذ أساسي','شيخ','شيخ كبير','زعيم طائفة'][life.sectRank.clamp(0,6)];

  void pickChoice(Ch c) {
    applyFx(c.fx);
    if (c.t.contains('انضم') && life.sect.isEmpty) { life.sect=sectNames[rng.nextInt(sectNames.length)]; life.sectRank=1; }
    if (c.t.contains('اشترِ وأدِر')) life.business='مشروع خاص';
    life.log.add('عمر ${life.age}: ${c.o}');
    setState(() { resultText=c.o; eventChoices=[]; });
    save();
  }
  Future<void> nextYear() async {
    life.age++;
    life.s['health']=life.s['health']!-(life.age>60?rnd(2,7):life.age>45?rnd(0,3):0);
    if (life.spouse.isNotEmpty) life.s['wealth']=life.s['wealth']!+rnd(0,10);
    await save();
    if (life.s['health']!<=0 || life.age>115 || (life.age>75 && rng.nextDouble()<(life.age-75)*0.03)) {
      die(); return;
    }
    showYear();
  }
  void die() {
    final ribbons = <String>[];
    if (life.s['fame']!>80) ribbons.add('🏆 أسطورة');
    if (life.s['karma']!>40) ribbons.add('😇 قديس');
    if (life.s['karma']!<-30) ribbons.add('😈 شيطان');
    if (life.prison>0) ribbons.add('⛓️ سجين سابق');
    if (life.sect.isEmpty&&life.ownSect==0) ribbons.add('🧭 جوّال وحيد');
    if (life.realm>=5) ribbons.add('⚡ متجاوز');
    if (life.children>=3) ribbons.add('👨‍👩‍👧‍👦 رب عائلة');
    if (life.ownSect==1) ribbons.add('🏯 مؤسس طائفة');
    if (ribbons.isEmpty) ribbons.add('🌾 حياة هادئة');
    life.ribbons=ribbons;
    final earned = 10 + life.realm*8 + (life.s['fame']!/5).floor() + life.children*3;
    metaKarma += earned; lives++;
    for (final r in ribbons) if(!metaRibbons.contains(r)) metaRibbons.add(r);
    setState(() { dead=true; eventTitle='انتهت حياة ${life.name}';
      eventText='متّ عن عمر ${life.age}، في Realm «${realms[life.realm]}».\nأشرطتك: ${ribbons.join('، ')}\nكارما مكتسبة: +$earned (المجموع $metaKarma)\n\nالموت ليس النهاية. روحك تتذكر…';
      eventChoices=[]; });
    save();
  }
}
extension on Life { int get innerTotal => s['inner']!; }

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
      Wrap(spacing: 6, runSpacing: 6, children: [
        chip('❤️ ${life.s['health']}'), chip('☯️ طاقة ${life.s['inner']}'), chip('⚔️ قوة ${life.power()}'),
        chip('🪙 ${life.s['wealth']}'), chip('🏆 ${life.s['fame']}'), chip('📍 ${regions[life.region]}'),
        if (life.system.isNotEmpty) chip('✨ ${life.system}'),
        if (life.dao.isNotEmpty) chip('🌀 ${life.dao}'),
      ]),
      const SizedBox(height: 14),
      Container(padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: panel, border: Border.all(color: borderC), borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(eventTitle, style: const TextStyle(color: gold, fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text(eventText, style: const TextStyle(color: paper, fontSize: 17, height: 1.9)),
          if (resultText.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12),
            child: Text(resultText, style: const TextStyle(color: Color(0xFF3DDC97), fontSize: 16, height: 1.8))),
        ])),
      const SizedBox(height: 14),
      if (dead) ...[
        bigBtn('🌅 ولادة جديدة — روحك تتذكر', ()=>setState((){started=false;choosingOrigin=true;}), primary: true),
        if (life.children>0) bigBtn('👶 أكمل كوارثك (ابنك يرث فنك ومشروعك)', (){
          final heir = Life(); heir.name='ابن ${life.name}'; heir.origin='وريث أسطورة';
          heir.s['sword']=life.s['sword']!~/2; heir.s['wealth']=life.s['wealth']!~/2;
          heir.artForms=life.artForms; heir.business=life.business; heir.sect=life.sect;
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
        bigBtn('🌀 تأمل في قوانين السماء', ()=>doYear('dao')),
        bigBtn('🛌 راحة وعلاج', ()=>doYear('rest')),
        bigBtn('🥋 مبارزة ودية (اقرأ خصمك)', ()=>duel(rnd(30,60)+life.realm*40)),
      ] else if (eventChoices.isNotEmpty)
        for (final c in eventChoices) bigBtn(c.t, ()=>pickChoice(c))
      else
        bigBtn('⏭️ العام التالي', nextYear, primary: true),
    ]));
  Widget characterPage() => ListView(padding: const EdgeInsets.all(16), children: [
    Text('${life.name} — ${life.origin}', style: const TextStyle(color: gold, fontSize: 20, fontWeight: FontWeight.bold)),
    const SizedBox(height: 6),
    Text('Realm: ${realms[life.realm]} — قوة قتالية: ${life.power()} — مبارزات: ${life.wins}/${life.duels}',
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
    var my = 0, opp = 0;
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
        content: Text('النقاط: أنت $my — الخصم $opp\n\n👁️ ${tell.$1}',
          style: const TextStyle(color: paper, fontSize: 16, height: 1.8)),
        actions: [
          for (final t in tells)
            TextButton(onPressed: ()=>Navigator.pop(ctx, t.$2), child: Text(t.$3)),
        ]));
      final powerEdge = life.power() - oppPower;
      if (pick == tell.$2) {
        my += powerEdge > 60 ? 2 : 1;
      } else if (powerEdge > 90 && rng.nextDouble() < 0.6) {
        my++; // Realm أعلى يصد حتى القراءة الخاطئة
      } else {
        opp++;
      }
    }
    final won = my >= 5;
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
