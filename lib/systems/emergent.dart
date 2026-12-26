part of '../main.dart';
// قصة يقودها اللاعب: لا حبكة مسبقة — أحداث تولد من أفعالك وحالتك وعلاقاتك
extension Emergent on _State {
  // سجل أفعال يبني سمعتك وقصتك
  void deed(String d) { life.flags.add('deed:$d'); }
  bool did(String d) => life.flags.contains('deed:$d');
  int deedCount() => life.flags.where((f) => f.startsWith('deed:')).length;

  // حدث قصصي ناشئ: يُختار حسب ما فعلته أنت، لا حسب جدول ثابت
  Future<bool> emergentStory() async {
    final candidates = <(String, String, List<Ch>)>[];
    // منافس يولد من مبارزاتك
    if (life.wins >= 3 && !did('rival_born')) {
      deed('rival_born');
      candidates.add(('منافس وُلد من انتصاراتك',
        'بعد ${life.wins} انتصارات، صار اسمك يُهمس في الساحات. مزارع شاب تحدّاك علنًا: «سأكون أنا من يكسر سلسلتك». قصتك صنعت خصمك.',
        [Ch('اقبل التحدي فورًا', {'fame':6,'health':-6}, 'قاتلت حتى الغروب. الجمهور لم ينسَ اسمك.'),
         Ch('تجاهله بازدراء', {'mind':3,'fame':-2}, 'غضبه صار وقودًا… سيعود.')]));
    }
    // الطائفة تتفاعل مع رتبتك
    if (life.sectRank >= 4 && !did('sect_politics')) {
      deed('sect_politics');
      candidates.add(('سياسة الطائفة',
        'صرت ${rankName()} في ${life.sect}. الشيوخ يتنافسون على ولائك، وتلميذ طموح يسمم سمعتك في الخفاء. السلطة التي بنيتها صارت عبئًا.',
        [Ch('واجه المفتري علنًا', {'fame':5,'karma':3}, 'انكشف كذبه أمام الجميع.'),
         Ch('العب لعبتهم', {'wealth':50,'karma':-4}, 'خرجت أغنى… وأقذر قليلًا.')]));
    }
    // ثروتك تجذب اللصوص
    if (life.s['wealth']! > 400 && !did('robbed')) {
      deed('robbed');
      candidates.add(('ثروتك جذبت العيون',
        'قافلتك تعرضت لكمين. اللصوص يعرفون اسمك ومالك — لأنك أنت من صرت غنيًا بما يكفي ليُسرق.',
        [Ch('قاتل بنفسك', {'health':-10,'fame':6}, 'هربوا وتركوا جرحاهم.'),
         Ch('ادفع وانسحب', {'wealth':-120}, 'المال يُعوّض. الرقبة لا.')]));
    }
    // كارماك تعود إليك
    if (life.s['karma']! > 40 && !did('karma_return')) {
      deed('karma_return');
      candidates.add(('الخير يعود',
        'غريب أنقذته يومًا عاد طبيبًا مشهورًا، وعالج جرحًا قديمًا في طاقتك مجانًا. أفعالك كتبت هذا الفصل.',
        [Ch('اشكره وادعمه', {'karma':5,'wealth':-20}, 'صار صديق عمر.'),
         Ch('اقبل بصمت', {'health':15}, 'جسدك صار أخف بعشر سنين.')]));
    }
    if (life.s['karma']! < -40 && !did('karma_dark')) {
      deed('karma_dark');
      candidates.add(('الظلام يعود',
        'عائلات من آذيتها تحالفت ضدك. صيادو جوائز يتبعون أثرك. ماضيك صار جيشًا.',
        [Ch('واجههم', {'health':-15,'fame':8}, 'نجوت، لكن الندوب بقيت.'),
         Ch('اختفِ سنة كاملة', {'wealth':-60,'mind':4}, 'عشت كظل حتى نسوك… تقريبًا.')]));
    }
    // عائلتك تصنع قصتها
    if (life.children >= 2 && !did('children_story')) {
      deed('children_story');
      candidates.add(('أبناؤك يكبرون',
        'ابنك الأكبر يريد ترك الطائفة ليصير تاجرًا، وابنتك تريد السيف. تربيتك لهم تحدد مصير العائلة.',
        [Ch('ادعم أحلامهم', {'karma':6,'charm':3}, 'صاروا فخرك في طريقين مختلفين.'),
         Ch('افرض طريقك عليهم', {'fame':4,'karma':-5}, 'أطاعوك… وبردت قلوبهم.')]));
    }
    // وحشك يختارك
    if (life.beastLvl >= 5 && !did('beast_bond')) {
      deed('beast_bond');
      candidates.add(('رابطة لا تُكسر',
        '${life.beast} أنقذ حياتك في كمين، وجرح جرحًا خطيرًا. العلاقة التي بنيتها بالتدريب صارت روحًا واحدة.',
        [Ch('عالجه بكل مالك', {'wealth':-80,'karma':6}, 'تعافى، وصارت رابطتكما أسطورة.'),
         Ch('دعه يشفى وحده', {'karma':-6}, 'تعافى… لكن عينيه تغيرتا.')]));
    }

    if (life.ownSect == 1 && life.disciples >= 20 && !did('sect_grows')) {
      deed('sect_grows');
      candidates.add(('طائفتك تكبر',
        '${life.disciples} تلميذًا ينادونك بالمعلم. طائفة مجاورة تعرض التحالف، وأخرى تهدد. ما بنيته صار قوة في القارة.',
        [Ch('تحالف وتوسع', {'fame':10,'wealth':60}, 'رايتك صارت تُرى من بعيد.'),
         Ch('ابقَ صغيرًا وآمنًا', {'karma':5,'mind':4}, 'الجودة قبل العدد.')]));
    }
    if (life.artForms >= 9 && !did('art_legend')) {
      deed('art_legend');
      candidates.add(('فنك صار أسطورة',
        'فنك ذو التسعة أشكال يُدرّس الآن في طوائف لم تزرها. مزارعون يقلدون حركاتك في الساحات.',
        [Ch('افتح مدرسة لفنك', {'fame':12,'wealth':80}, 'اسمك صار منهجًا.'),
         Ch('احتفظ بسر الشكل الأخير', {'inner':10}, 'الغموض قوة.')]));
    }
    if (life.realm >= 4 && !did('realm_awe')) {
      deed('realm_awe');
      candidates.add(('هيبة Realm عالٍ',
        'حين تدخل مدينة، تنحني الرؤوس. طفل سألك: «هل أنت بطل؟» قوتك التي بنيتها غيّرت نظرة العالم إليك.',
        [Ch('كن قدوة رحيمة', {'karma':8,'fame':6}, 'حكاياتك تُروى للأطفال.'),
         Ch('استمتع بالهيبة', {'fame':10,'karma':-4}, 'الخوف أيضًا احترام.')]));
    }
    if (life.spouse.isNotEmpty && life.age > 50 && !did('old_love')) {
      deed('old_love');
      candidates.add(('حب العمر',
        '${life.spouse} ما زال بجانبك بعد كل هذه السنين. الشعر ابيضّ، واليد ما زالت دافئة.',
        [Ch('رحلة أخيرة معًا', {'health':10,'karma':5}, 'ضحكتما كشابين.'),
         Ch('ازرع بستانًا باسمه', {'wealth':-40,'fame':5}, 'سيبقى بعدكما.')]));
    }
    if (candidates.isEmpty) return false;
    final c = candidates[rng.nextInt(candidates.length)];
    final pick = await showDialog<Ch>(context: context, barrierDismissible: false,
      builder: (ctx) => AlertDialog(backgroundColor: panel,
        title: Text('📖 ${c.$1}', style: const TextStyle(color: gold, fontSize: 17)),
        content: Text(c.$2, style: const TextStyle(color: paper, height: 1.9, fontSize: 15.5)),
        actions: [for (final ch in c.$3)
          TextButton(onPressed: () => Navigator.pop(ctx, ch), child: Text(ch.t))]));
    if (pick != null) {
      applyFx(pick.fx);
      life.log.add('عمر ${life.age} — ${c.$1}: ${pick.o}');
    }
    await save();
    if (life.s['health']! <= 0) { die(); return true; }
    showYear();
    return true;
  }
}
