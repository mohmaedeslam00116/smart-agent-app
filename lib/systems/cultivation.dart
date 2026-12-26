part of '../main.dart';
// المرحلة 2: جذور روحية، سلالات، خيمياء، وحوش، تشكيلات، عوالم سرية، مزادات، محن برق
extension Cultivation on _State {
  static const roots = ['جذر نفايات خماسي','جذر مختلط','جذر ناري','جذر مائي','جذر برق متحول','جذر جليد متحول','جذر فراغ أسطوري'];
  static const bloodlines = ['بشرية عادية','دم تنين نائم','دم عنقاء','سلالة شيطانية','دم إمبراطور قديم','جسد فوضى بدائي'];
  void assignRootBloodline() {
    final roll = rng.nextDouble() + life.s['luck']! / 400;
    life.root = roll > 0.97 ? roots[6] : roll > 0.88 ? roots[4 + rng.nextInt(2)]
        : roll > 0.55 ? roots[2 + rng.nextInt(2)] : roll > 0.25 ? roots[1] : roots[0];
    if (life.origin.contains('تنين')) life.bloodline = bloodlines[1];
    else if (life.origin.contains('شيطانية')) life.bloodline = bloodlines[3];
    else if (rng.nextDouble() < 0.06) life.bloodline = bloodlines[2 + rng.nextInt(4)];
    if (life.root.contains('أسطوري')) life.s['inner']=life.s['inner']!+15;
    if (life.bloodline != bloodlines[0]) life.s['body']=life.s['body']!+8;
  }
  // تركيزات المرحلة 2 تُستدعى من doYear
  String? phase2Focus(String focus) {
    switch (focus) {
      case 'alchemy':
        life.herbs += rnd(1, 4);
        if (life.herbs >= 3) {
          life.herbs -= 3;
          if (rng.nextDouble() < 0.55 + life.alchemyLvl * 0.05) {
            life.pills++; life.alchemyLvl = min(9, life.alchemyLvl + (rng.nextDouble()<0.4?1:0));
            return '🔥 صقلت حبة اختراق! (حبوبك: ${life.pills}، خيمياء مستوى ${life.alchemyLvl})';
          }
          return '💥 انفجر الفرن! خسرت الأعشاب وحواجبك مؤقتًا.';
        }
        return '🌿 جمعت أعشابًا روحية (معك ${life.herbs}، تحتاج 3 للصقل).';
      case 'pill':
        if (life.pills > 0) {
          life.pills--; life.toxicity += 1;
          final gain = rnd(8, 16);
          life.s['inner']=life.s['inner']!+gain;
          return '💊 ابتلعت حبة اختراق: +$gain تشي. سمّية الحبوب: ${life.toxicity} (تضعف الاختراق).';
        }
        return 'لا حبوب معك. اصقل أولًا بالخيمياء.';
      case 'beast':
        if (life.beast.isEmpty) {
          if (rng.nextDouble() < 0.45) {
            life.beast = ['ذئب قمر','ثعلب نار','سلحفاة جبل','نسر برق','أفعى يشم'][rng.nextInt(5)];
            life.beastLvl = 1;
            return '🐾 روّضت وحشًا روحيًا: ${life.beast}!';
          }
          life.s['health']=life.s['health']!-rnd(3,9);
          return '🐾 حاولت ترويض وحش فعضّك وهرب.';
        }
        life.beastLvl = min(9, life.beastLvl + 1);
        return '🐾 درّبت ${life.beast} حتى المستوى ${life.beastLvl}. قوته تضاف لقوتك.';
      case 'formation':
        life.formationLvl = min(9, life.formationLvl + 1);
        life.s['mind']=life.s['mind']!+2;
        return '🔯 أتقنت تشكيلًا جديدًا (مستوى ${life.formationLvl}): يحميك في المحن والاختراق.';
    }
    return null;
  }
  // عالم سري أو مزاد: فرصة سنوية من عمر 14
  Future<bool> specialYear() async {
    if (life.age < 14 || rng.nextDouble() > 0.22) return false;
    final isAuction = rng.nextBool();
    final items = ['سيف روحي ناطق','خاتم فراغ','بيضة وحش نادر','مخطوطة فن محظور','قلب تنين','مرآة كشف التصنيف'];
    final item = items[rng.nextInt(items.length)];
    final price = rnd(80, 300);
    final choice = await showDialog<String>(context: context, barrierDismissible: false,
      builder: (ctx) => AlertDialog(backgroundColor: panel,
        title: Text(isAuction ? '🔨 مزاد دار هو العظيم' : '🌀 عالم سري فُتح!',
          style: const TextStyle(color: gold)),
        content: Text(isAuction
            ? 'يُعرض «$item» بسعر يبدأ $price فضية. معك ${life.s['wealth']}. القاعة مليئة بعيون جشعة.'
            : 'بوابة عالم سري ظهرت قربك! كنوز ومخاطر، وكثيرون لا يعودون.',
          style: const TextStyle(color: paper, height: 1.8)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'no'), child: const Text('انسحب بأمان')),
          TextButton(onPressed: () => Navigator.pop(ctx, 'yes'),
            child: Text(isAuction ? 'زايد!' : 'ادخل!')),
        ]));
    if (choice != 'yes') { life.log.add('عمر ${life.age}: انسحب من ${isAuction?'المزاد':'العالم السري'}.'); await save(); return true; }
    HapticFeedback.heavyImpact();
    if (isAuction) {
      if (life.s['wealth']! < price) {
        life.log.add('عمر ${life.age}: لم يكفِ مالك للمزايدة على $item.');
      } else if (rng.nextDouble() < 0.6) {
        life.s['wealth']=life.s['wealth']!-price;
        if (item.contains('سيف')) life.weapon = item;
        else if (item.contains('بيضة')) { life.beast='وحش من بيضة مزاد'; life.beastLvl=2; }
        else { life.s['inner']=life.s['inner']!+20; life.s['fame']=life.s['fame']!+10; }
        life.log.add('عمر ${life.age}: فزت بـ«$item» في المزاد!');
      } else {
        life.s['wealth']=life.s['wealth']!-price~/3;
        life.log.add('عمر ${life.age}: خسرت المزاد على $item بعد حرب أسعار.');
      }
    } else {
      final roll = rng.nextDouble() + life.s['luck']! / 300;
      if (roll > 0.75) {
        life.s['inner']=life.s['inner']!+25; life.herbs+=5; life.s['fame']=life.s['fame']!+12;
        life.log.add('عمر ${life.age}: خرجت من العالم السري بكنوز عظيمة!');
      } else if (roll > 0.4) {
        life.s['inner']=life.s['inner']!+10; life.s['health']=life.s['health']!-rnd(5,15);
        life.log.add('عمر ${life.age}: نجوت من العالم السري بجروح وغنيمة صغيرة.');
      } else {
        life.s['health']=life.s['health']!-rnd(20,40);
        life.log.add('عمر ${life.age}: العالم السري كاد يبتلعك. نجوت بأعجوبة.');
      }
    }
    await save();
    if (life.s['health']! <= 0) { die(); return true; }
    showYear();
    return true;
  }
}
