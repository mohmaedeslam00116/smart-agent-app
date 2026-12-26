part of '../main.dart';
// حالة اللعبة ومنطق السنوات والأحداث والموت والكارما

class _State extends State<GamePage> {
  Life life = Life();
  bool started = false, dead = false, choosingOrigin = false;
  int tab = 0, metaKarma = 0, lives = 0;
  List<String> metaRibbons = [];
  String eventTitle = '', eventText = '', resultText = '';
  List<Ch> eventChoices = [];
  bool awaitingYear = true;
  final nameCtrl = TextEditingController();
  String pendingNpc = '';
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
    final prev = p.getString('life');
    if (prev != null) await p.setString('life_bak', prev); // نسخة احتياطية قبل الكتابة
    await p.setString('life', jsonEncode(life.toJson()));
    await p.setInt('karma', metaKarma); await p.setInt('lives', lives);
    await p.setStringList('ribbons', metaRibbons);
    if (mounted) setState(() {});
  }
  Future<void> continueLife() async {
    final p = await SharedPreferences.getInstance();
    var raw = p.getString('life');
    try {
      if (raw != null) life = Life.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      raw = p.getString('life_bak'); // الحفظ تالف: ارجع للنسخة الاحتياطية
      if (raw != null) life = Life.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    }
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
    notes.addAll(arcNotes());
    life.log.add('عمر ${life.age}: ${notes.join(' ')}');
    await save();
    // بطولة كل 5 سنوات
    if (life.age>=16 && life.age%5==0) { await tournament(); }
    if (life.age == 16 && !life.flags.contains('awakened')) await awakeningCeremony();
    if (await characterEvent()) return;
    // حدث عشوائي
    final pool = [...events, ...events2].where((e)=>life.age>=e.a&&life.age<=e.b&&
      (e.g=='any'||(e.g=='nosect'&&life.sect.isEmpty)||(e.g=='family'&&life.spouse.isNotEmpty))).toList();
    final ev = pool[rng.nextInt(pool.length)];
    setState(() { eventTitle=ev.t; eventText='${notes.join('\n')}\n\n${ev.x}'; eventChoices=ev.c; resultText=''; });
  }
  String rankName() => ['بلا رتبة','تلميذ خارجي','تلميذ داخلي','تلميذ أساسي','شيخ','شيخ كبير','زعيم طائفة'][life.sectRank.clamp(0,6)];

  void pickChoice(Ch c) {
    applyFx(c.fx);
    if (pendingNpc.isNotEmpty) {
      addRel(pendingNpc, c.t.contains('تجاهل') || c.t.contains('ارفض') ? -8 : 8);
      if (c.t.contains('ساعده مهما')) life.flags.add('debt');
      pendingNpc = '';
    }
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
      eventText='${endingTitle()}\nمتّ عن عمر ${life.age}، في Realm «${realms[life.realm]}» بتصنيف ${life.rank}.\nأشرطتك: ${ribbons.join('، ')}\nكارما مكتسبة: +$earned (المجموع $metaKarma)\n\nالموت ليس النهاية. روحك تتذكر…';
      eventChoices=[]; });
    save();
  }
}
extension on Life { int get innerTotal => s['inner']!; }

