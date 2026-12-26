part of '../main.dart';
// تعمق: أحداث عميقة متسلسلة تولد من تاريخك، وأخبار منتقاة، وإرث وريث موسع
extension Deep on _State {
  // أخبار منتقاة: لا أكثر من 4 أخبار سنويًا، الأهم أولًا
  List<String> siftNews(List<String> all) {
    final scored = all.map((n) => (n, n.contains('طائفتك') || n.contains('الحاصد') || n.contains('كمين') ? 3
        : n.contains('شائعة') || n.contains('مهمة') ? 2 : 1)).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(4).map((e) => e.$1).toList();
  }
  // حدث عميق متسلسل: مرحلة ثانية لأفعال سابقة
  Future<bool> deepEvent() async {
    final cands = <(String,String,List<Ch>)>[];
    if (did('rival_born') && !did('rival_returns') && life.age > 25) {
      deed('rival_returns');
      cands.add(('المنافس يعود','من تحدّاك شابًا عاد الآن بفن جديد وندبة تحمل اسمك. «سنوات وأنا أتدرب لهذا اليوم».',
        [Ch('مبارزة أخيرة باحترام',{'fame':10,'health':-8},'انتهت بعناق لا بدم. صرتما أسطورة مزدوجة.'),
         Ch('ارفض وادعه لشاي',{'karma':6,'mind':4},'ضحك وبكى. بعض الحروب تنتهي بكوب.')]));
    }
    if (life.flags.contains('memory:قاتل في بطولة التصنيف') && !did('fame_price') && life.s['fame']!>60) {
      deed('fame_price');
      cands.add(('ثمن الشهرة','معجبون يتبعونك، ومقلدون ينتحلون اسمك ويسرقون به. شهرتك صارت عملة بيد غيرك.',
        [Ch('طارد المنتحلين',{'fame':6,'health':-5},'أمسكت بثلاثة. الرابع هرب باسمك.'),
         Ch('تجاهلهم',{'karma':3,'fame':-5},'الاسم يكبر وحده… بأخطاء غيرك.')]));
    }
    if (life.children>=1 && life.age>=55 && !did('legacy_talk')) {
      deed('legacy_talk');
      cands.add(('حديث الإرث','ابنك سألك: «ماذا تترك لنا؟ مالًا، أم اسمًا، أم عدوًا؟» سؤال عمر كامل.',
        [Ch('علّمه فنك كاملًا',{'karma':8},'الشكل الأخير صار سر العائلة.'),
         Ch('اترك له مالًا وحرية',{'wealth':-100,'karma':5},'اختار طريقه بنفسه. فخرت به.')]));
    }
    if (life.realm>=3 && !did('upper_offer')) {
      deed('upper_offer');
      cands.add(('عرض المبعوثين','مبعوث من العالم العلوي عرض عليك: «اخدمنا، ونعفيك من الفرز». خيانة قارتك مقابل نجاتك.',
        [Ch('ارفض بشرف',{'karma':10,'fame':8},'ابتسم المبعوث: «سنراك في الفرز إذن».'),
         Ch('اقبل سرًا',{'wealth':200,'karma':-15},'النجاة لها ثمن… وضميرك يدفعه كل ليلة.')]));
    }
    if (cands.isEmpty) return false;
    final c = cands[rng.nextInt(cands.length)];
    final pick = await showDialog<Ch>(context: context, barrierDismissible: false,
      builder: (ctx)=>AlertDialog(backgroundColor: panel,
        title: Text('📖 ${c.$1}', style: const TextStyle(color: gold, fontSize: 17)),
        content: Text(c.$2, style: const TextStyle(color: paper, height: 1.9, fontSize: 15.5)),
        actions: [for (final ch in c.$3) TextButton(onPressed: ()=>Navigator.pop(ctx,ch), child: Text(ch.t))]));
    if (pick!=null) { applyFx(pick.fx); life.log.add('عمر ${life.age} — ${c.$1}: ${pick.o}'); spreadMemory(c.$1, pick.fx['karma']??0); }
    await save();
    if (life.s['health']!<=0) { die(); return true; }
    showYear(); return true;
  }
}
