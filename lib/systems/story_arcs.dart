part of '../main.dart';
// سلاسل قصصية مترابطة: قرار اليوم يفتح حدثًا بعد سنوات (flags في الحفظ)
extension StoryArcs on _State {
  // حفل الإيقاظ في عمر 16: حجر التصنيف يحكم عليك
  Future<void> awakeningCeremony() async {
    final score = life.s['inner']! + life.s['sword']! + life.s['fist']! + life.s['luck']!;
    final rank = score > 130 ? 'SSS' : score > 105 ? 'SS' : score > 85 ? 'S' :
        score > 65 ? 'A' : score > 50 ? 'B' : score > 38 ? 'C' : score > 26 ? 'D' :
        score > 16 ? 'E' : 'F';
    life.rank = rank;
    life.flags.add('awakened'); assignRootBloodline();
    final power = {'SSS':'شقّ الفراغ','SS':'عين الزمن','S':'قلب التنين','A':'نار العنقاء',
      'B':'ظل سريع','C':'قبضة حديدية','D':'حاسة حادة','E':'نفس طويل','F':'قدرة نائمة'}[rank]!;
    await showDialog(context: context, barrierDismissible: false, builder: (ctx) => AlertDialog(
      backgroundColor: panel,
      title: const Text('🪨 حفل الإيقاظ', style: TextStyle(color: gold)),
      content: Text('يدك على حجر التصنيف… النور ينفجر!\n\nتصنيفك: $rank\nقدرتك الخارقة: $power\n\n${rank == 'F' ? 'ضحك يملأ الساحة. لكنك تعرف: القمامة اليوم قد تصير إمبراطورًا غدًا.' : 'الساحة كلها تصمت. الطوائف ستتنافس عليك.'}',
        style: const TextStyle(color: paper, fontSize: 16, height: 1.9)),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ابدأ الصعود'))]));
    if (rank == 'F') { life.s['luck'] = life.s['luck']! + 8; addRel('rival', -10); }
    if (score > 85) { life.s['fame'] = life.s['fame']! + 20; addRel('master', 10); }
    life.log.add('عمر 16: حفل الإيقاظ — تصنيف $rank، قدرة: $power');
    await save();
  }
  // بذور سلاسل: تُزرع في أحداث وتُحصد بعد سنوات
  List<String> arcNotes() {
    final notes = <String>[];
    if (life.flags.contains('debt') && life.age > 30 && !life.flags.contains('debt_paid')) {
      life.flags.add('debt_paid'); life.s['wealth'] = life.s['wealth']! + 200;
      notes.add('💰 من أنقذته قبل سنوات عاد وسدد دينه أضعافًا: +200 فضة.');
    }
    if (relOf('enemy') < -30 && life.age > 25 && !life.flags.contains('ambush')) {
      life.flags.add('ambush'); life.s['health'] = life.s['health']! - 20;
      notes.add('🗡️ كمين ليلي من الظل الأحمر! نجوت جريحًا. الانتقام قادم.');
    }
    if (relOf('love') > 40 && life.spouse.isEmpty && life.age >= 20) {
      life.spouse = 'يويه تشينغ'; notes.add('💍 يويه تشينغ قبلت الزواج بك بعد سنوات من القرب.');
    }
    if (relOf('rival') > 30 && !life.flags.contains('rival_brother')) {
      life.flags.add('rival_brother'); life.s['fame'] = life.s['fame']! + 10;
      notes.add('🤝 لي فنغ صار أخاك في السلاح بعد عداوة عمر.');
    }
    return notes;
  }
  String endingTitle() {
    if (life.realm >= 8) return '👑 نهاية الإمبراطور الخالد';
    if (life.s['karma']! < -40) return '😈 نهاية الشيطان الذي أرعب القارة';
    if (life.s['karma']! > 60) return '😇 نهاية القديس الذي بكته المدن';
    if (life.ownSect == 1 && life.disciples > 50) return '🏯 نهاية مؤسس عصر جديد';
    if (life.s['fame']! > 100) return '🏆 نهاية الأسطورة الخالدة';
    if (life.rank == 'F' && life.realm >= 4) return '🗑️➡️👑 نهاية القمامة التي صارت إمبراطورًا';
    return '🌾 نهاية حياة هادئة منسية';
  }
}
