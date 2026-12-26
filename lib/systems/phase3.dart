part of '../main.dart';
// المرحلة 3: عالم حي أعمق — عشائر ووراثة، حروب إمبراطوريات، غزو عالم علوي، مهرجانات موسمية
extension Phase3 on _State {
  List<String> phase3Year() {
    final news = <String>[];
    final clans = ['عشيرة التنين','عشيرة اللوتس','عشيرة العنقاء','دار هو للمزادات','عشيرة الظل'];
    // سياسة عشائر ووراثة
    if (rng.nextDouble() < 0.25) {
      final c = clans[rng.nextInt(clans.length)];
      news.add(['🏯 $c أعلنت وريثًا جديدًا بعد صراع دموي على الخلافة.',
        '🏯 زواج سياسي بين $c و${clans[rng.nextInt(clans.length)]} غيّر موازين القارة.',
        '🏯 اغتيال في $c! الأصابع تشير لخصومها.'][rng.nextInt(3)]);
    }
    // حرب إمبراطوريات
    if (rng.nextDouble() < 0.18 && life.age >= 16) {
      news.add('👑 حرب بين إمبراطورية اليشم وإمبراطورية الحديد! المزارعون يُجنّدون قسرًا.');
      if (life.realm >= 2 && rng.nextDouble() < 0.5) {
        life.s['fame']=life.s['fame']!+rnd(5,15); life.s['health']=life.s['health']!-rnd(5,15);
        news.add('⚔️ قاتلت في الحرب وعدت باسم أكبر وجروح أعمق.');
      }
    }
    // مهرجان موسمي
    if (life.age % 4 == 0 && life.age >= 8) {
      final fest = ['مهرجان الفوانيس','مهرجان الحصاد','مهرجان السيف','ليلة النجوم الساقطة'][rng.nextInt(4)];
      life.s['charm']=life.s['charm']!+2; life.s['health']=min(130,life.s['health']!+5);
      news.add('🏮 $fest في ${regions[life.region]}! أكل وضحك وذكريات.');
    }
    // غزو العالم العلوي — حدث العصر، مرة في الحياة غالبًا
    if (life.age >= 40 && !life.flags.contains('invasion') && rng.nextDouble() < 0.12) {
      life.flags.add('invasion');
      news.add('🌀 بوابة العالم العلوي انفتحت! مبعوثون يفرزون المصنّفين العالين في كل القارة!');
      if (life.realm >= 4) {
        life.s['health']=life.s['health']!-rnd(10,25); life.s['fame']=life.s['fame']!+20;
        news.add('🔥 قاتلت المبعوثين بنفسك ونجوت. اسمك صار أسطورة المقاومة.');
      } else {
        news.add('اختبأت كغيرك، وشاهدت العالين يُساقون. الدرس: القمة خطر.');
      }
    }
    // اقتصاد مناطق: منطقتك تزدهر أو تذبل
    if (rng.nextDouble() < 0.2) {
      if (rng.nextBool()) { life.s['wealth']=life.s['wealth']!+rnd(10,40); news.add('🌾 ${regions[life.region]} ازدهرت هذا العام، وجيبك امتلأ.'); }
      else { life.s['wealth']=max(0,life.s['wealth']!-rnd(10,40)); news.add('🌪️ كارثة في ${regions[life.region]} أكلت جزءًا من مالك.'); }
    }
    return news;
  }
}
