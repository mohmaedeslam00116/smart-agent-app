part of '../main.dart';
// نموذج حياة واحدة + تسلسل الحفظ (JSON بإصدار)

class Life {
  String name = 'وو مينغ', origin = '', sect = '', spouse = '', business = '', dao = '', system = '', beast = '';
  int age = 0, realm = 0, sectRank = 0, office = 0, region = 0, children = 0, align = 0;
  int ownSect = 0, disciples = 0, artForms = 0, prison = 0, wins = 0, duels = 0;
  Map<String, int> s = {'body':10,'inner':5,'sword':5,'fist':5,'light':8,'mind':10,'charm':10,'luck':10,'health':80,'wealth':20,'fame':0,'karma':0};
  List<String> arts = [], log = [], ribbons = [];
  String rank = 'غير مصنّف';
  String root = 'غير مكتشف', bloodline = 'بشرية عادية', weapon = '';
  int herbs = 0, pills = 0, alchemyLvl = 0, beastLvl = 0, formationLvl = 0, toxicity = 0;
  Map<String,int> rel = {};
  Set<String> flags = {};
  int power() => (weapon.isEmpty?0:25) + beastLvl*10 + s['body']! + s['inner']! * 2 + max<int>(s['sword']!, s['fist']!) + s['light']! + realm * 60 + artForms * 8;
  Map<String, dynamic> toJson() => {'v':1,'name':name,'origin':origin,'sect':sect,'spouse':spouse,'business':business,'dao':dao,'system':system,'beast':beast,'age':age,'realm':realm,'sectRank':sectRank,'office':office,'region':region,'children':children,'align':align,'ownSect':ownSect,'disciples':disciples,'artForms':artForms,'prison':prison,'wins':wins,'duels':duels,'s':s,'arts':arts,'log':log,'ribbons':ribbons,'rank':rank,'rel':rel,'flags':flags.toList(),'root':root,'bloodline':bloodline,'weapon':weapon,'herbs':herbs,'pills':pills,'alchemyLvl':alchemyLvl,'beastLvl':beastLvl,'formationLvl':formationLvl,'toxicity':toxicity};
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
    l.rank=o['rank']??'غير مصنّف';
    (o['rel'] as Map?)?.forEach((k,v)=>l.rel[k.toString()]=(v as num).toInt());
    l.flags=((o['flags'] as List?)??[]).map((e)=>e.toString()).toSet();
    l.root=o['root']??'غير مكتشف'; l.bloodline=o['bloodline']??'بشرية عادية'; l.weapon=o['weapon']??'';
    l.herbs=o['herbs']??0; l.pills=o['pills']??0; l.alchemyLvl=o['alchemyLvl']??0;
    l.beastLvl=o['beastLvl']??0; l.formationLvl=o['formationLvl']??0; l.toxicity=o['toxicity']??0;
    return l;
  }
}

