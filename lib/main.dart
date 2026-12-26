import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const MusannifApp());

const realms = ['فانٍ', 'تنقية التشي', 'تأسيس القاعدة', 'النواة الذهبية', 'الروح الوليدة', 'تحول الروح', 'سيد السماوات'];
const gold = Color(0xFFE8C476), jade = Color(0xFF3DDC97), paper = Color(0xFFF3EAD8);
const muted = Color(0xFF93A3C2), borderC = Color(0xFF2A3A5E), panel = Color(0xFF101828);
final rng = Random();
int rnd(int a, int b) => a + rng.nextInt(b - a + 1);

class G {
  String name = 'لين يي';
  int day = 1, energy = 3, realm = 0, stage = 1, xp = 0;
  int hp = 120, maxHp = 120, qi = 50, maxQi = 50;
  int atk = 15, def = 6, spd = 11, luck = 10;
  int stones = 40, pills = 2, herbs = 2, alchemy = 1;
  int fame = 0, exposure = 0, wins = 0, weapon = 0, armor = 0, petLvl = 1;
  int relGirl = 0, relElder = 0, relRival = 0;
  String pet = '', node = 'intro', questKind = '', questText = '';
  int questNeed = 0, questProg = 0, questReward = 0;
  Set<String> flags = {};
  int xpNeed() => 70 + realm * 90 + stage * 25;
  Map<String, dynamic> toJson() => {
        'name': name, 'day': day, 'energy': energy, 'realm': realm, 'stage': stage, 'xp': xp,
        'hp': hp, 'maxHp': maxHp, 'qi': qi, 'maxQi': maxQi, 'atk': atk, 'def': def, 'spd': spd,
        'luck': luck, 'stones': stones, 'pills': pills, 'herbs': herbs, 'alchemy': alchemy,
        'fame': fame, 'exposure': exposure, 'wins': wins, 'weapon': weapon, 'armor': armor,
        'pet': pet, 'petLvl': petLvl, 'node': node, 'relGirl': relGirl, 'relElder': relElder,
        'relRival': relRival, 'flags': flags.toList(), 'questKind': questKind, 'questText': questText,
        'questNeed': questNeed, 'questProg': questProg, 'questReward': questReward,
        'lastSeen': DateTime.now().millisecondsSinceEpoch,
      };
  static G fromJson(Map<String, dynamic> o) {
    final g = G();
    g.name = o['name'] ?? g.name; g.day = o['day'] ?? 1; g.energy = o['energy'] ?? 3;
    g.realm = o['realm'] ?? 0; g.stage = o['stage'] ?? 1; g.xp = o['xp'] ?? 0;
    g.hp = o['hp'] ?? 120; g.maxHp = o['maxHp'] ?? 120; g.qi = o['qi'] ?? 50; g.maxQi = o['maxQi'] ?? 50;
    g.atk = o['atk'] ?? 15; g.def = o['def'] ?? 6; g.spd = o['spd'] ?? 11; g.luck = o['luck'] ?? 10;
    g.stones = o['stones'] ?? 40; g.pills = o['pills'] ?? 2; g.herbs = o['herbs'] ?? 2;
    g.alchemy = o['alchemy'] ?? 1; g.fame = o['fame'] ?? 0; g.exposure = o['exposure'] ?? 0;
    g.wins = o['wins'] ?? 0; g.weapon = o['weapon'] ?? 0; g.armor = o['armor'] ?? 0;
    g.pet = o['pet'] ?? ''; g.petLvl = o['petLvl'] ?? 1; g.node = o['node'] ?? 'hub';
    g.relGirl = o['relGirl'] ?? 0; g.relElder = o['relElder'] ?? 0; g.relRival = o['relRival'] ?? 0;
    g.flags = ((o['flags'] as List?) ?? []).map((e) => e.toString()).toSet();
    g.questKind = o['questKind'] ?? ''; g.questText = o['questText'] ?? '';
    g.questNeed = o['questNeed'] ?? 0; g.questProg = o['questProg'] ?? 0; g.questReward = o['questReward'] ?? 0;
    final awayH = min((DateTime.now().millisecondsSinceEpoch - (o['lastSeen'] ?? 0)) / 3600000, 10.0);
    if (awayH >= 0.5) { g.xp += (awayH * 14 * (1 + g.realm * 0.4)).toInt(); g.herbs += (awayH / 3).floor(); }
    return g;
  }
}

class Choice {
  final String t, sub; final bool enabled, primary;
  const Choice(this.t, [this.sub = '', this.enabled = true, this.primary = false]);
}
class Enemy {
  final String icon, name, rank, face, scene, place;
  int hp; final int maxHp, atk, def, xp, stones;
  Enemy(this.icon, this.name, this.rank, this.face, this.scene, this.place, this.hp, this.maxHp, this.atk, this.def, this.xp, this.stones);
}

class MusannifApp extends StatelessWidget {
  const MusannifApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'المُصنِّف',
        theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: const Color(0xFF05070D)),
        home: const Directionality(textDirection: TextDirection.rtl, child: GamePage()),
      );
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> with TickerProviderStateMixin {
  G g = G();
  bool started = false, hasSave = false;
  String scene = 'night', face = 'none', place = 'طائفة السحابة الزرقاء';
  String speaker = '', shown = '', fullText = '', toastMsg = '';
  bool typing = false, breakMode = false;
  List<Choice> choices = [];
  Enemy? enemy;
  Completer<void>? sayC;
  Completer<int>? choiceC;
  Completer<String>? breakC;
  Timer? typeTimer, toastTimer;
  final nameCtrl = TextEditingController();
  late final AnimationController particles;

  @override
  void initState() {
    super.initState();
    particles = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => hasSave = p.getString('save') != null);
    });
  }
  @override
  void dispose() { particles.dispose(); typeTimer?.cancel(); super.dispose(); }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('save', jsonEncode(g.toJson()));
    if (mounted) setState(() {});
  }
  void toast(String t) {
    setState(() => toastMsg = t);
    toastTimer?.cancel();
    toastTimer = Timer(const Duration(milliseconds: 2300), () { if (mounted) setState(() => toastMsg = ''); });
  }
  void setScene(String s, String f, String p) => setState(() { scene = s; face = f; place = p; });

  Future<void> say(String sp, String text) {
    setState(() { speaker = sp; fullText = text; shown = ''; typing = true; choices = []; });
    typeTimer?.cancel();
    var i = 0;
    typeTimer = Timer.periodic(const Duration(milliseconds: 16), (t) {
      i = min(i + 2, text.length);
      if (mounted) setState(() => shown = text.substring(0, i));
      if (i >= text.length) { t.cancel(); if (mounted) setState(() => typing = false); }
    });
    sayC = Completer<void>();
    return sayC!.future;
  }
  Future<void> narr(String t) => say('', t);
  Future<void> sys(String t) => say('【 نظام المُصنِّف 】', t);
  void tap() {
    if (choices.isNotEmpty || breakMode) return;
    if (typing) { typeTimer?.cancel(); setState(() { shown = fullText; typing = false; }); return; }
    final c = sayC; sayC = null; c?.complete();
  }
  Future<int> choose(List<Choice> list) {
    setState(() => choices = list);
    choiceC = Completer<int>();
    return choiceC!.future.then((i) { if (mounted) setState(() => choices = []); return i; });
  }
  void gainXp(int n) { g.xp += n; if (g.xp >= g.xpNeed()) toast('🌩️ تشيك مكتمل — يمكنك الاختراق'); }
  void questProgress(String kind) {
    if (g.questKind != kind) return;
    g.questProg++;
    if (g.questProg >= g.questNeed) {
      g.stones += g.questReward; gainXp(40);
      toast('📋 اكتملت المهمة! +${g.questReward} حجر');
      g.questKind = ''; g.questText = '';
    }
  }
  Future<void> startGame(bool newGame) async {
    if (newGame) { g = G(); g.name = nameCtrl.text.trim().isEmpty ? 'لين يي' : nameCtrl.text.trim(); }
    else {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString('save');
      if (raw != null) g = G.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    }
    setState(() => started = true);
    await save();
    story();
  }

  // ---------- الواجهة ----------
  @override
  Widget build(BuildContext context) {
    if (!started) return titleScreen();
    return Scaffold(
      body: SafeArea(
        child: Stack(children: [
          Column(children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.40, child: sceneView()),
            hud(),
            Expanded(child: dialogView()),
          ]),
          if (toastMsg.isNotEmpty)
            Positioned(top: 14, left: 20, right: 20, child: Center(child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(color: const Color(0xFF141E35), border: Border.all(color: gold),
                  borderRadius: BorderRadius.circular(999)),
              child: Text(toastMsg, style: const TextStyle(color: Colors.white, fontSize: 15)),
            ))),
        ]),
      ),
    );
  }
  Widget titleScreen() => Scaffold(body: Container(
        decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, -0.4), radius: 1.2,
            colors: [Color(0xFF1D2C52), Color(0xFF0A1020), Color(0xFF04060C)])),
        padding: const EdgeInsets.all(26),
        child: Center(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('🪨', style: TextStyle(fontSize: 58)),
          const Text('المُصنِّف', style: TextStyle(fontSize: 54, color: gold, fontWeight: FontWeight.bold)),
          const Text('عودة القمامة — شوان هوان × قوى خارقة', style: TextStyle(fontSize: 18, color: Color(0xFFC9D4EA))),
          const SizedBox(height: 14),
          const Text('متَّ بتصنيف F… قمامة الطائفة، ضحكة الجميع.\nثم استيقظت في صباح حفل الإيقاظ، قبل عشر سنوات،\nومعك شيء لم يملكه أحد: نظام يرى التصنيف الحقيقي لكل إنسان…\nوذاكرة كل الكنوز التي سيكتشفها غيرك.',
              textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 15.5, height: 1.9)),
          const SizedBox(height: 18),
          SizedBox(width: 340, child: TextField(controller: nameCtrl, maxLength: 16, textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 18),
              decoration: InputDecoration(hintText: 'اسمك في هذه الحياة…', hintStyle: const TextStyle(color: muted),
                  filled: true, fillColor: const Color(0xFF0D1526),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: borderC))))),
          const SizedBox(height: 8),
          ElevatedButton(onPressed: () => startGame(true),
              style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: const Color(0xFF1C1405),
                  padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              child: const Text('⏳ عد بالزمن', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold))),
          if (hasSave) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: () => startGame(false),
                style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFC9D4EA), side: const BorderSide(color: borderC),
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                child: const Text('▶️ أكمل رحلتك', style: TextStyle(fontSize: 15))),
          ],
        ]))),
      ));
  Widget sceneView() => Stack(fit: StackFit.expand, children: [
        AnimatedBuilder(animation: particles, builder: (_, __) =>
            CustomPaint(painter: ScenePainter(scene, face, particles.value))),
        Positioned(top: 10, right: 12, child: chip('📍 $place')),
        Positioned(top: 10, left: 12, child: chip('${g.energy > 1 ? '☀️' : '🌙'} اليوم ${g.day}')),
      ]);
  Widget chip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(color: Colors.black.withOpacity(0.5),
            border: Border.all(color: gold.withOpacity(0.5)), borderRadius: BorderRadius.circular(999)),
        child: Text(t, style: const TextStyle(color: gold, fontSize: 12.5)),
      );
  Widget bar(double frac, List<Color> colors, String label) => Container(
        height: 13, decoration: BoxDecoration(color: const Color(0xFF161F33), borderRadius: BorderRadius.circular(999),
            border: Border.all(color: borderC)),
        child: Stack(children: [
          FractionallySizedBox(widthFactor: frac.clamp(0.0, 1.0), child: Container(
              decoration: BoxDecoration(gradient: LinearGradient(colors: colors), borderRadius: BorderRadius.circular(999)))),
          Center(child: Text(label, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white,
              shadows: [Shadow(color: Colors.black, blurRadius: 3)]))),
        ]),
      );
  Widget hud() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 2),
        child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          chip('🥋 ${realms[g.realm]}${g.realm > 0 ? ' ${g.stage}' : ''}'),
          chip('🪨 ${g.stones}'), chip('⚡ ${g.energy}'), chip('🌿 ${g.herbs}'),
          chip('🏆 ${g.fame}'), chip('👁️ ${g.exposure}'),
          SizedBox(width: 130, child: bar(g.hp / g.maxHp, [const Color(0xFFC62F3B), const Color(0xFFFF7A59)], '❤️ ${max(0, g.hp)}/${g.maxHp}')),
          SizedBox(width: 130, child: bar(g.qi / g.maxQi, [const Color(0xFF1E9E75), jade], '🔵 ${g.qi}/${g.maxQi}')),
        ]),
      );
  Widget dialogView() => GestureDetector(
        onTap: tap,
        behavior: HitTestBehavior.opaque,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (speaker.isNotEmpty)
              Text(speaker, style: TextStyle(color: speaker.contains('نظام') ? const Color(0xFFB18CFF) : gold,
                  fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 4),
            Text(shown, style: const TextStyle(fontSize: 19, height: 1.95, color: paper)),
            if (enemy != null) ...[
              const SizedBox(height: 8),
              bar(enemy!.hp / enemy!.maxHp, [const Color(0xFF7C3AED), const Color(0xFFDB2777)],
                  '${enemy!.icon} ${enemy!.name} — ${max(0, enemy!.hp)}/${enemy!.maxHp}'),
            ],
            if (breakMode) BreakthroughBar(onDone: (r) { final c = breakC; breakC = null; c?.complete(r); }),
            const SizedBox(height: 10),
            for (var i = 0; i < choices.length; i++)
              Padding(padding: const EdgeInsets.only(bottom: 9), child: choiceButton(choices[i], i)),
            if (choices.isEmpty && !breakMode)
              const Padding(padding: EdgeInsets.only(top: 8),
                  child: Text('▼ اضغط للمتابعة', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 13))),
          ]),
        ),
      );
  Widget choiceButton(Choice c, int i) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: c.enabled ? () { final cc = choiceC; choiceC = null; cc?.complete(i); } : null,
          borderRadius: BorderRadius.circular(14),
          child: Opacity(opacity: c.enabled ? 1 : 0.4, child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: c.primary
                  ? [const Color(0xFF8A6A1F), const Color(0xFFC9A24A)]
                  : [const Color(0xFF182238), panel]),
              border: Border.all(color: c.primary ? gold : const Color(0xFF33466E)),
              borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.t, style: TextStyle(fontSize: 16.5, height: 1.55,
                  color: c.primary ? const Color(0xFF1C1405) : paper,
                  fontWeight: c.primary ? FontWeight.bold : FontWeight.normal)),
              if (c.sub.isNotEmpty)
                Text(c.sub, style: TextStyle(fontSize: 13,
                    color: c.primary ? const Color(0xFF4A3A10) : muted)),
            ]),
          )),
        ),
      );
}

// ================= الرسم =================
class ScenePainter extends CustomPainter {
  final String scene, face; final double t;
  ScenePainter(this.scene, this.face, this.t);
  static const skies = {
    'sect': [Color(0xFF1B2A4A), Color(0xFF2C4A6E), Color(0xFF7FA8C9)],
    'night': [Color(0xFF050816), Color(0xFF101736), Color(0xFF26355E)],
    'forest': [Color(0xFF0C2418), Color(0xFF17452E), Color(0xFF2D6A44)],
    'arena': [Color(0xFF3A1C10), Color(0xFF7A3B16), Color(0xFFC97B3D)],
    'void': [Color(0xFF2A1650), Color(0xFF120826), Color(0xFF05030D)],
    'cave': [Color(0xFF14100C), Color(0xFF2B2118), Color(0xFF453322)],
  };
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: skies[scene] ?? skies['night']!).createShader(rect));
    // قمر
    final moonC = Offset(size.width * 0.16, size.height * 0.2);
    canvas.drawCircle(moonC, 46, Paint()..color = const Color(0xFFFFF0BE).withOpacity(0.18));
    canvas.drawCircle(moonC, 30, Paint()..color = const Color(0xFFFFFBE8));
    canvas.drawCircle(moonC + const Offset(10, -6), 26, Paint()..color = const Color(0xFFE8D9A8).withOpacity(0.55));
    // جبال
    void mountains(double base, double amp, Color color, double seed) {
      final path = Path()..moveTo(0, size.height);
      for (var i = 0; i <= 6; i++) {
        final x = size.width * i / 6;
        final y = size.height * base - amp * (0.5 + 0.5 * sin(seed + i * 1.7));
        path.lineTo(x, y);
      }
      path.lineTo(size.width, size.height); path.close();
      canvas.drawPath(path, Paint()..color = color);
    }
    mountains(0.78, size.height * 0.34, const Color(0x8C0A1020), 1.3);
    mountains(0.92, size.height * 0.24, const Color(0xD9050810), 4.1);
    // جزيئات نور صاعدة
    final prng = Random(42);
    for (var i = 0; i < 30; i++) {
      final x = prng.nextDouble() * size.width;
      final speed = 0.4 + prng.nextDouble() * 0.8;
      final y = size.height * (1 - ((t * speed + prng.nextDouble()) % 1));
      final r = 1.2 + prng.nextDouble() * 2.4;
      canvas.drawCircle(Offset(x + sin(t * 6.28 + i) * 8, y), r,
          Paint()..color = const Color(0xFFFFEBB4).withOpacity(0.75));
    }
    drawPortrait(canvas, size);
  }
  void drawPortrait(Canvas canvas, Size size) {
    if (face == 'none') return;
    final cx = size.width / 2, base = size.height, h = size.height * 0.88;
    final bob = sin(t * 6.28) * 4;
    if (face == 'beast' || face == 'dragon') {
      final body = face == 'dragon' ? const Color(0xFF14532D) : const Color(0xFF232733);
      final head = face == 'dragon' ? const Color(0xFF166534) : const Color(0xFF2C3244);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, base - h * 0.28 + bob), width: h * 0.62, height: h * 0.56), Paint()..color = body);
      canvas.drawCircle(Offset(cx, base - h * 0.66 + bob), h * 0.21, Paint()..color = head);
      final ear = Paint()..color = face == 'dragon' ? gold : body;
      canvas.drawPath(Path()..moveTo(cx - h * 0.16, base - h * 0.8 + bob)..lineTo(cx - h * 0.24, base - h * 1.02 + bob)..lineTo(cx - h * 0.04, base - h * 0.84 + bob)..close(), ear);
      canvas.drawPath(Path()..moveTo(cx + h * 0.16, base - h * 0.8 + bob)..lineTo(cx + h * 0.24, base - h * 1.02 + bob)..lineTo(cx + h * 0.04, base - h * 0.84 + bob)..close(), ear);
      final eye = Paint()..color = face == 'dragon' ? const Color(0xFFFFD166) : const Color(0xFFFF5D5D);
      canvas.drawCircle(Offset(cx - h * 0.08, base - h * 0.68 + bob), 4.5, eye);
      canvas.drawCircle(Offset(cx + h * 0.08, base - h * 0.68 + bob), 4.5, eye);
      final fang = Paint()..color = Colors.white;
      for (final dx in [-0.09, -0.03, 0.03, 0.09]) {
        canvas.drawPath(Path()..moveTo(cx + h * dx - 5, base - h * 0.54 + bob)
          ..lineTo(cx + h * dx + 5, base - h * 0.54 + bob)..lineTo(cx + h * dx, base - h * 0.44 + bob)..close(), fang);
      }
      return;
    }
    final styles = {
      'hero': [const Color(0xFF274B73), const Color(0xFF14100C), gold],
      'elder': [const Color(0xFF3D3D4D), const Color(0xFFD8D8E0), const Color(0xFF9AA3B8)],
      'rival': [const Color(0xFF6E1423), const Color(0xFF0C0C10), gold],
      'girl': [const Color(0xFF7A4A8C), const Color(0xFF2A1608), const Color(0xFFFFB7D5)],
      'bully': [const Color(0xFF4D3A1E), const Color(0xFF1C1206), const Color(0xFF8A6A3A)],
    };
    final st = styles[face] ?? styles['hero']!;
    final robe = st[0], hair = st[1], accent = st[2];
    final top = base - h + bob;
    // رداء
    canvas.drawPath(Path()
      ..moveTo(cx, top + h * 0.34)
      ..quadraticBezierTo(cx - h * 0.34, top + h * 0.44, cx - h * 0.3, base)
      ..lineTo(cx + h * 0.3, base)
      ..quadraticBezierTo(cx + h * 0.34, top + h * 0.44, cx, top + h * 0.34)
      ..close(), Paint()..color = robe);
    canvas.drawPath(Path()..moveTo(cx, top + h * 0.34)..lineTo(cx - h * 0.1, base)..lineTo(cx + h * 0.1, base)..close(),
        Paint()..color = Colors.black.withOpacity(0.22));
    // ياقة وحزام
    canvas.drawPath(Path()..moveTo(cx - h * 0.11, top + h * 0.36)..lineTo(cx, top + h * 0.52)..lineTo(cx + h * 0.11, top + h * 0.36)
      ..lineTo(cx + h * 0.07, top + h * 0.33)..lineTo(cx, top + h * 0.44)..lineTo(cx - h * 0.07, top + h * 0.33)..close(),
        Paint()..color = accent);
    canvas.drawRRect(RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, top + h * 0.78), width: h * 0.42, height: 13), const Radius.circular(6)),
        Paint()..color = accent);
    // رأس وشعر
    canvas.drawCircle(Offset(cx, top + h * 0.2), h * 0.145, Paint()..color = const Color(0xFFF0C8A0));
    canvas.drawArc(Rect.fromCircle(center: Offset(cx, top + h * 0.19), radius: h * 0.155),
        pi * 0.95, pi * 1.1, false, Paint()..color = hair..style = PaintingStyle.stroke..strokeWidth = h * 0.07);
    canvas.drawCircle(Offset(cx, top + h * 0.045), h * 0.045, Paint()..color = hair);
    canvas.drawRect(Rect.fromCenter(center: Offset(cx, top + h * 0.02), width: 5, height: h * 0.09), Paint()..color = accent);
    if (face == 'elder') {
      canvas.drawPath(Path()..moveTo(cx - h * 0.07, top + h * 0.3)
        ..quadraticBezierTo(cx, top + h * 0.62, cx + h * 0.07, top + h * 0.3)
        ..quadraticBezierTo(cx, top + h * 0.44, cx - h * 0.07, top + h * 0.3)..close(),
          Paint()..color = const Color(0xFFD8D8E0));
    }
    if (face == 'girl') {
      canvas.drawCircle(Offset(cx - h * 0.15, top + h * 0.12), 9, Paint()..color = const Color(0xFFFFB7D5));
      canvas.drawCircle(Offset(cx + h * 0.15, top + h * 0.12), 9, Paint()..color = const Color(0xFFFFB7D5));
    }
    final eyeP = Paint()..color = const Color(0xFF1A1410);
    canvas.drawCircle(Offset(cx - h * 0.055, top + h * 0.21), 3.2, eyeP);
    canvas.drawCircle(Offset(cx + h * 0.055, top + h * 0.21), 3.2, eyeP);
    canvas.drawArc(Rect.fromCenter(center: Offset(cx, top + h * 0.26), width: h * 0.09, height: h * 0.05),
        0.15 * pi, 0.7 * pi, false, Paint()..color = const Color(0xFF8A5A4A)..style = PaintingStyle.stroke..strokeWidth = 2.4);
  }
  @override
  bool shouldRepaint(ScenePainter old) => true;
}

class BreakthroughBar extends StatefulWidget {
  final void Function(String) onDone;
  const BreakthroughBar({super.key, required this.onDone});
  @override
  State<BreakthroughBar> createState() => _BreakthroughBarState();
}
class _BreakthroughBarState extends State<BreakthroughBar> with SingleTickerProviderStateMixin {
  late final AnimationController ctrl;
  late final double zoneL, zoneW;
  @override
  void initState() {
    super.initState();
    zoneW = 0.30; zoneL = 0.2 + rng.nextDouble() * 0.45;
    ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  }
  @override
  void dispose() { ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Column(children: [
        const Padding(padding: EdgeInsets.only(top: 8),
            child: Text('أوقف الإبرة داخل المنطقة الخضراء لحظة اكتمال التشي!', style: TextStyle(color: Color(0xFFC9D4EA)))),
        const SizedBox(height: 10),
        AnimatedBuilder(animation: ctrl, builder: (_, __) => LayoutBuilder(builder: (_, box) {
              final w = box.maxWidth;
              return Stack(children: [
                Container(height: 30, decoration: BoxDecoration(color: const Color(0xFF141C2F),
                    border: Border.all(color: const Color(0xFF33466E)), borderRadius: BorderRadius.circular(999))),
                Positioned(left: w * zoneL, width: w * zoneW, top: 0, bottom: 0,
                    child: Container(decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [jade.withOpacity(0.25), jade.withOpacity(0.8), jade.withOpacity(0.25)]),
                        borderRadius: BorderRadius.circular(999)))),
                Positioned(left: w * ctrl.value - 2.5, top: 0, bottom: 0,
                    child: Container(width: 5, color: Colors.white)),
              ]);
            })),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: ElevatedButton(
          onPressed: () {
            final pos = ctrl.value, center = zoneL + zoneW / 2, dist = (pos - center).abs();
            widget.onDone(dist <= zoneW / 2 ? 'hit' : dist <= zoneW ? 'near' : 'miss');
          },
          style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: const Color(0xFF1C1405),
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          child: const Text('🌩️ الآن!', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        )),
      ]);
}

// ================= منطق اللعبة =================
extension GameLogic on _GamePageState {
  Future<String> battle(Enemy e) async {
    setState(() => enemy = e);
    setScene(e.scene, e.face, e.place);
    await narr('⚔️ ${e.icon} ${e.name} يقف أمامك! [تصنيف النظام: ${e.rank}]');
    var combo = 0, breakGauge = 0;
    var broken = false, charging = false;
    while (true) {
      if (mounted) setState(() {});
      final idx = await choose([
        const Choice('👊 ضربة التشي', 'ضرر ثابت + استعادة تشي'),
        Choice('🌌 شقّ الفراغ', 'تقنيتك الخارقة ×2.6 — 30 تشي', g.qi >= 30),
        const Choice('🛡️ وضع الدفاع', 'نصف الضرر القادم + تشي'),
        Choice('💊 حبة شفاء ×${g.pills}', 'اشفِ 45% من صحتك', g.pills > 0),
        const Choice('🏃 انسحب', 'فرصة نجاح حسب سرعتك'),
      ]);
      var guarding = false;
      if (idx == 0 || idx == 1) {
        var mult = 1.0;
        if (idx == 1) { g.qi -= 30; mult = 2.6; }
        combo++;
        final comboBonus = 1 + min(combo - 1, 5) * 0.07;
        final crit = rng.nextInt(100) < 14 + g.luck * 0.6;
        var dmg = ((g.atk + g.weapon + g.realm * 9) * mult * comboBonus * rnd(85, 118) / 100 - e.def).toInt();
        if (crit) dmg = (dmg * 1.8).toInt();
        dmg = max(1, dmg); e.hp -= dmg;
        if (idx == 0) g.qi = min(g.maxQi, g.qi + 10);
        breakGauge += idx == 1 ? 38 : 16;
        await narr(idx == 1
            ? '🌌 يدك تشق الهواء نفسه! $dmg ضرر${crit ? ' — ضربة قاتلة! 💥' : ''}${combo >= 3 ? ' 🔥 كومبو ×$combo' : ''}'
            : '👊 ضربتك تصيب ${e.name}: $dmg ضرر${crit ? ' — نقدية! 💥' : ''}');
        if (breakGauge >= 100 && !broken) {
          broken = true; charging = false;
          await narr('💥 كسرتَ حرس العدو! توازنه انهار وسيفقد دوره القادم.');
        }
      } else if (idx == 2) {
        guarding = true; combo = 0; g.qi = min(g.maxQi, g.qi + 22);
        await narr('🛡️ اتخذت وضع الدفاع، والتشي يدور حولك كدرع.');
      } else if (idx == 3) {
        g.pills--; final h = (g.maxHp * 0.45).toInt(); g.hp = min(g.maxHp, g.hp + h);
        await narr('💊 ابتلعت حبة الشفاء. +$h صحة.');
      } else {
        if (rng.nextInt(100) < 42 + g.spd * 2) {
          await narr('🏃 انسحبت بذكاء. من يعيش اليوم ينتقم غدًا.');
          setState(() => enemy = null); await save(); return 'fled';
        }
        await narr('🚫 قطع العدو طريقك! لا هروب الآن.');
      }
      if (mounted) setState(() {});
      if (e.hp > 0 && g.pet.isNotEmpty && rng.nextDouble() < 0.6) {
        final pd = ((8 + g.petLvl * 5) * rnd(80, 130) / 100).toInt();
        e.hp -= pd;
        await narr('🐾 ${g.pet} ينقض على العدو! $pd ضرر إضافي.');
      }
      if (e.hp <= 0) {
        setState(() => enemy = null);
        g.wins++; g.fame += 2; g.exposure = min(100, g.exposure + 1);
        gainXp(e.xp); g.stones += e.stones;
        if (rng.nextDouble() < 0.55) g.herbs += rnd(1, 2);
        questProgress('hunt');
        await narr('🏆 انتصار! سقط ${e.icon} ${e.name}. +${e.xp} خبرة، +${e.stones} حجر روحي.');
        await save(); return 'won';
      }
      await Future.delayed(const Duration(milliseconds: 420));
      if (broken) {
        broken = false; breakGauge = 0;
        await narr('💫 ${e.name} يترنح عاجزًا هذا الدور!');
      } else if (charging) {
        charging = false;
        var dmg = max(1, (e.atk * 1.9 * rnd(85, 115) / 100 - g.def - g.armor - g.realm * 4).toInt());
        if (guarding) dmg ~/= 2;
        g.hp -= dmg;
        await narr('💥 أطلق ${e.name} ضربته المشحونة! تلقيت $dmg ضرر${guarding ? ' (خفّضه دفاعك)' : ''}.');
      } else if (rng.nextDouble() < 0.24) {
        charging = true;
        await narr('⚠️ ${e.name} يجمع طاقته… ضربة مدمرة قادمة الدورة القادمة! دافع أو اقتله الآن.');
      } else if (rng.nextInt(100) < (g.spd * 0.6).clamp(4, 30)) {
        await narr('💨 تفاديت هجوم ${e.name} في آخر لحظة!');
      } else {
        var dmg = max(1, (e.atk * rnd(82, 120) / 100 - g.def - g.armor - g.realm * 4).toInt());
        if (guarding) dmg ~/= 2;
        g.hp -= dmg;
        await narr('${e.icon} ${e.name} يضربك: $dmg ضرر.');
      }
      if (mounted) setState(() {});
      await save();
      if (g.hp <= 0) {
        setState(() => enemy = null);
        g.hp = (g.maxHp * 0.55).toInt(); g.stones = max(0, g.stones - 30);
        await narr('💀 ظلام… ثم صوت النظام: [تم إنقاذ المضيف. خسارة 30 حجرًا.] استيقظت في غرفتك، والدرس محفور في جسدك.');
        await save(); return 'lost';
      }
    }
  }

  Future<void> doBreakthrough() async {
    setScene('night', 'hero', 'قمة الجبل — ليلة الاختراق');
    await narr('🌩️ جلست فوق القمة، والغيوم تدور فوقك كوحش يستيقظ. برق السماء يختبر كل من يجرؤ على الصعود.');
    setState(() => breakMode = true);
    breakC = Completer<String>();
    final result = await breakC!.future;
    setState(() => breakMode = false);
    if (result == 'hit') {
      g.realm = min(g.realm + 1, realms.length - 1); g.stage = 1; g.xp = 0;
      g.maxHp += 50; g.maxQi += 24; g.hp = g.maxHp; g.qi = g.maxQi; g.atk += 6; g.def += 3;
      await narr('⚡💥 البرق يضربك… فيمتصه جسدك! اختراق مثالي! أنت الآن في Realm «${realms[g.realm]}».');
      toast('🌩️ ${realms[g.realm]}');
    } else if (result == 'near') {
      g.realm = min(g.realm + 1, realms.length - 1); g.stage = 1; g.xp = 0;
      g.maxHp += 38; g.maxQi += 18; g.hp = (g.maxHp * 0.6).toInt(); g.qi = g.maxQi; g.atk += 5; g.def += 2;
      await narr('⚡ نجحت بصعوبة! دم في فمك، لكنك في Realm «${realms[g.realm]}».');
    } else {
      g.xp ~/= 2; g.hp -= (g.maxHp * 0.35).toInt();
      await narr('🌩️💔 أخطأت لحظة الاكتمال! البرق مزّق تشيك. خسرت نصف خبرتك وكدت تموت.');
      if (g.hp <= 0) { g.hp = (g.maxHp * 0.4).toInt(); await narr('استيقظت في غرفتك بعد يومين. السماء لا ترحم المتسرعين.'); }
    }
    await save();
  }

  Future<void> story() async {
    if (g.node == 'intro') { await intro(); } else { await hub(); }
  }
  Future<void> intro() async {
    setScene('night', 'none', 'ساحة الإيقاظ — قبل عشر سنوات');
    await narr('آخر ما تتذكره: سيفٌ في صدرك، وضحكٌ فوق جثتك. «قمامة تصنيف F… أخيرًا مات».');
    await narr('ثم… شمس. هواء. وصفوف من الشباب أمام حجر التصنيف. هذا صباح حفل الإيقاظ. أنت في السادسة عشرة من جديد.');
    await sys('تم تفعيل نظام المُصنِّف. أرى التصنيف الحقيقي لكل كائن، وكل فرصة قبل أن تقع.');
    setScene('sect', 'elder', 'ساحة الإيقاظ');
    await say('الشيخ مو', 'التالي! ${g.name}… تقدم وضع يدك على الحجر. ولا تُخجلنا كالعادة.');
    final c = await choose([
      const Choice('✋ ضع يدك كما في الحياة السابقة', 'تعرف ما سيحدث: تصنيف F وإهانة علنية'),
      const Choice('🩸 عضّ إصبعك واخلط دمك بالحجر', 'في حياتك السابقة سمعت أن الدم يوقظ ما هو نائم…'),
      const Choice('👁️ افحص الحجر بالنظام أولًا', 'ماذا يخفي هذا الحجر فعلًا؟'),
    ]);
    if (c == 2) {
      await sys('حجر التصنيف: أثر قديم. يقيس القدرة الظاهرة فقط. تحذير: طاقة مخفية داخل المضيف — تصنيفها الحقيقي SSS، نائمة منذ الولادة.');
      await narr('قلبك يدق كالطبول. SSS؟! طوال حياتك السابقة كنت تحمل وحشًا نائمًا ولم تعرف!');
      final c2 = await choose([
        const Choice('🩸 الدم إذن. أيقظ الوحش', 'الآن فهمت لماذا ماتت عائلتك…'),
        const Choice('✋ يد عادية، وإخفاء القوة', 'من يخفي سيفه يعيش أطول'),
      ]);
      if (c2 == 0) { await awakenBlood(); } else { await awakenHidden(); }
    } else if (c == 1) { await awakenBlood(); } else { await awakenHidden(); }
  }
  Future<void> awakenBlood() async {
    setScene('void', 'hero', 'ساحة الإيقاظ');
    await narr('قطرة دم تسقط على الحجر… فيتشقق! نور بنفسجي ينفجر إلى السماء، والساحة كلها ترجع خطوة إلى الوراء.');
    await sys('تم إيقاظ القدرة المخفية: شقّ الفراغ. التصنيف الحقيقي: SSS. التصنيف المعروض للعالم: A — حمايةً للمضيف.');
    setScene('sect', 'elder', 'ساحة الإيقاظ');
    await say('الشيخ مو', 'تصنيف… A؟! مستحيل! هذا الفتى كان…');
    setScene('sect', 'rival', 'ساحة الإيقاظ');
    await say('لي فنغ', 'همف. حظ عابر. الساحة وحدها تحكم يا ${g.name}.');
    await sys('لي فنغ — التصنيف الظاهر A، الحقيقي B+. سيخون الطائفة بعد ثلاث سنوات مقابل حبة نواة ذهبية.');
    g.flags.add('blood'); g.atk += 6; g.luck += 5; g.relElder += 1; g.exposure += 10;
    await narr('تبتسم بهدوء. في حياتك السابقة، هذا اليوم كان بداية جحيمك. هذه المرة، سيكون بداية جحيمهم.');
    g.node = 'hub'; await save(); await hub();
  }
  Future<void> awakenHidden() async {
    setScene('sect', 'elder', 'ساحة الإيقاظ');
    await narr('يدك تلمس الحجر… فيضيء بلون باهت. حرف واحد يظهر: F. ضحكٌ مألوف يملأ الساحة.');
    await sys('أحسنت. القدرة SSS ما تزال نائمة وآمنة. التفعيل التدريجي ممكن عبر التدريب والقتال.');
    setScene('sect', 'girl', 'ساحة الإيقاظ');
    await say('يويه تشينغ', 'لا تسمع لهم. التصنيف لا يصنع الإنسان… أراك في قاعة التدريب؟');
    await sys('يويه تشينغ — تصنيف S حقيقي، تخفيه عائلتها. الوحيدة التي دافعت عنك في حياتك السابقة… وماتت لأجل ذلك.');
    g.flags.add('hidden'); g.relGirl += 2; g.luck += 3;
    await narr('تُخفي ابتسامتك. هذه المرة ستحميها أنت. وكل كنز تعرف مكانه… سيكون لك قبل أن يولد أصحابه.');
    g.node = 'hub'; await save(); await hub();
  }
}

extension HubLogic on _GamePageState {
  Future<void> hub() async {
    while (true) {
      setScene('sect', 'hero', 'طائفة السحابة الزرقاء');
      if (mounted) setState(() {});
      final list = <Choice>[];
      if (!g.flags.contains('ch2') && g.day >= 3) {
        list.add(const Choice('📖 الفصل الثاني: تحدي لي فنغ', 'يستدعيك أمام الطائفة كلها', true, true));
      } else if (g.flags.contains('ch2') && !g.flags.contains('ch3')) {
        list.add(const Choice('📖 الفصل الثالث: كنز الجبل الخلفي', 'ذاكرتك تقول: اليوم يظهر الكنز', true, true));
      } else if (g.flags.contains('ch3') && !g.flags.contains('ch4') && g.day >= 6) {
        list.add(const Choice('📖 الفصل الرابع: بطولة الطائفة', 'ثلاث مباريات… والجائزة تقنية سرية', true, true));
      } else if (g.flags.contains('ch4') && !g.flags.contains('ch5') && g.day >= 9) {
        list.add(const Choice('📖 الفصل الخامس: مزاد المدينة', 'خاتم قديم سيُباع بثمن بخس… وفيه روح خالد', true, true));
      } else if (g.flags.contains('ch5') && !g.flags.contains('ch6') && g.day >= 12) {
        list.add(const Choice('📖 الفصل السادس: ليلة الخيانة', 'ذاكرتك تصرخ: الليلة يُهاجم جناح يويه تشينغ', true, true));
      } else if (g.flags.contains('ch6') && !g.flags.contains('ch7') && g.day >= 16) {
        list.add(const Choice('📖 الفصل السابع: موجة الوحوش', 'تعرف الموعد… لكن من يصدق قمامة تصنيف F؟', true, true));
      } else if (g.flags.contains('ch7') && !g.flags.contains('ch8') && g.day >= 20) {
        list.add(const Choice('📖 الفصل الثامن: العالم السري', 'بوابة تفتح مرة كل مئة عام', true, true));
      }
      list.addAll([
        Choice('🧘 تدريب في قاعة التشي', '+خبرة وتشي — يستهلك طاقة', g.energy >= 1),
        Choice('🌲 صيد في البرية', 'وحوش وغنائم وأعشاب — يستهلك طاقة', g.energy >= 1),
        Choice('⚗️ قاعة الكيمياء', 'اصنع حبوبك من الأعشاب — مستوى ${g.alchemy}'),
        Choice('📋 مهمة النظام اليومية', g.questKind.isNotEmpty ? 'جارية: ${g.questText} (${g.questProg}/${g.questNeed})' : 'مهمة جديدة بمكافأة'),
        const Choice('🏪 سوق الطائفة', 'حبوب ومعدات وزيادات دائمة'),
        const Choice('📜 سجل القدر', 'أحداث المستقبل التي تعرفها'),
        Choice('🌩️ اختراق Realm', g.xp >= g.xpNeed() ? 'تشيك مكتمل! واجه برق السماء' : 'خبرة ${g.xp}/${g.xpNeed()}', g.xp >= g.xpNeed()),
        const Choice('🌙 نم وانهِ اليوم', 'استعد صحتك وطاقتك'),
      ]);
      await say('', 'اليوم ${g.day} في حياتك الثانية. ماذا تفعل؟');
      final c = list[await choose(list)];
      if (c.t.contains('الفصل الثاني')) { await chapter2(); }
      else if (c.t.contains('الفصل الثالث')) { await chapter3(); }
      else if (c.t.contains('الفصل الرابع')) { await chapter4(); }
      else if (c.t.contains('الفصل الخامس')) { await chapter5(); }
      else if (c.t.contains('الفصل السادس')) { await chapter6(); }
      else if (c.t.contains('الفصل السابع')) { await chapter7(); }
      else if (c.t.contains('الفصل الثامن')) { await chapter8(); }
      else if (c.t.startsWith('🧘')) {
        g.energy--;
        var xp = rnd(26, 42) + g.realm * 10;
        if (g.flags.contains('ring')) xp = (xp * 1.5).toInt();
        gainXp(xp); g.qi = min(g.maxQi, g.qi + 22); questProgress('train');
        await narr('🧘 جلست في دائرة التشي. قدرتك النائمة تنبض مع كل نفس. +$xp خبرة.');
        if (rng.nextDouble() < 0.3) {
          setScene('sect', 'girl', 'قاعة التدريب');
          await say('يويه تشينغ', 'أنت مختلف مؤخرًا… عيناك كمن عاش عمرًا كاملًا. تدرّب معي؟');
          final cc = await choose([const Choice('🥋 تدرّب معها', '+خبرة وعلاقة'), const Choice('🙏 اعتذر بأدب', 'لا وقت للعواطف… بعد')]);
          if (cc == 0) { g.relGirl++; gainXp(24); await narr('🥋 تبادلتما الضربات حتى الغروب. ضحكتها… لم تسمعها منذ عشر سنوات. +24 خبرة'); }
        }
      } else if (c.t.startsWith('🌲')) {
        g.energy--;
        final beasts = [
          Enemy('🐺', 'ذئب العظام', 'E', 'beast', 'forest', 'برية الوحوش', 70, 70, 13, 2, 42, 26),
          Enemy('🦂', 'عقرب السم', 'D', 'beast', 'forest', 'برية الوحوش', 62, 62, 17, 1, 50, 34),
          Enemy('👺', 'غول الجبل', 'D+', 'beast', 'forest', 'برية الوحوش', 120, 120, 19, 5, 72, 48),
          Enemy('🦅', 'نسر البرق', 'C', 'beast', 'forest', 'برية الوحوش', 95, 95, 24, 3, 92, 66),
        ];
        final b = beasts[rng.nextInt(min(2 + g.realm, beasts.length))];
        final m = 1 + g.realm * 0.5 + g.day * 0.02;
        await battle(Enemy(b.icon, b.name, b.rank, b.face, b.scene, b.place,
            (b.hp * m).toInt(), (b.hp * m).toInt(), (b.atk * m).toInt(), (b.def * m).toInt(),
            (b.xp * m).toInt(), (b.stones * m).toInt()));
      } else if (c.t.startsWith('⚗️')) { await alchemy(); }
      else if (c.t.startsWith('📋')) { await dailyQuest(); }
      else if (c.t.startsWith('🏪')) { await shop(); }
      else if (c.t.startsWith('📜')) { await fateLog(); }
      else if (c.t.startsWith('🌩️')) { await doBreakthrough(); }
      else if (c.t.startsWith('🌙')) {
        g.day++; g.energy = 3; g.hp = g.maxHp; g.qi = g.maxQi;
        await narr('🌙 نمت نومًا عميقًا. يوم جديد، وخطوة أخرى نحو القمة. اليوم ${g.day}');
        if (g.exposure >= 50 && !g.flags.contains('spy')) {
          g.flags.add('spy');
          await sys('⚠️ انكشافك تجاوز 50. جاسوس يتبعك منذ أيام… قوتك لم تعد سرًا كاملًا.');
        }
        final dawn = rng.nextDouble();
        if (dawn < 0.22) {
          setScene('sect', 'bully', 'ساحة الطائفة — الفجر');
          await say('تلميذ متنمر', 'انظروا! بطلنا المزعوم يستيقظ أخيرًا. أراهن أنك اشتريت انتصاراتك!');
          final cc = await choose([
            const Choice('👊 صفعة واحدة أمام الجميع', 'وجهه سيتذكر هذا الدرس'),
            const Choice('😏 «اشتريتها؟ إذن بكم تبيع كرامتك؟»', 'حرب كلامية'),
            const Choice('🚶 تجاهله', 'لا وقت للحشرات'),
          ]);
          if (cc == 0) { g.fame += 5; g.exposure = min(100, g.exposure + 3); await narr('👊 صفعة واحدة… طار مترين وسقط في حوض الماء. الساحة كلها تصفق! +5 شهرة'); }
          else if (cc == 1) { g.fame += 4; g.luck += 1; await narr('انفجر الجمهور ضحكًا عليه. وجهه صار أرجوانيًا. +4 شهرة'); }
          else { await narr('مضيت بهدوء. أحيانًا أقوى صفعة هي ألا تنظر أصلًا.'); }
        } else if (dawn < 0.4) {
          final gift = rnd(20, 60); g.stones += gift;
          await narr('🎁 وجدت كيس أحجار عند بابك مع ورقة: «من معجب مجهول». +$gift حجرًا.');
        } else if (dawn < 0.55) {
          g.herbs += 2;
          await narr('🌿 مطر روحي ليلي أنبت أعشابًا نادرة قرب نافذتك. +2 أعشاب.');
        }
      }
      if (mounted) setState(() {});
      await save();
    }
  }

  Future<void> dailyQuest() async {
    setScene('void', 'none', 'نافذة النظام');
    if (g.questKind.isNotEmpty) {
      await sys('المهمة الجارية: ${g.questText} — التقدم ${g.questProg}/${g.questNeed}. المكافأة ${g.questReward} حجرًا.');
      return;
    }
    final qs = [('train', 2, 'تدرّب مرتين اليوم', 60), ('hunt', 2, 'اهزم وحشين في البرية', 90), ('hunt', 3, 'اهزم 3 وحوش', 140)];
    final q = qs[rng.nextInt(qs.length)];
    g.questKind = q.$1; g.questNeed = q.$2; g.questText = q.$3; g.questReward = q.$4; g.questProg = 0;
    await sys('مهمة يومية جديدة: ${g.questText}. المكافأة: ${g.questReward} حجرًا وخبرة. الفشل؟ لا عقاب… هذه المرة.');
    await save();
  }
  Future<void> alchemy() async {
    setScene('cave', 'elder', 'قاعة الكيمياء');
    await say('الخيميائي العجوز', 'أعشابك ${g.herbs}، مستواك ${g.alchemy}. الفرن جاهز… والنار لا ترحم المبتدئين.');
    final c = await choose([
      Choice('💊 اصنع حبة شفاء (عشبتان)', 'فرصة نجاح حسب مستواك وحظك', g.herbs >= 2),
      Choice('🔥 اصنع حبة غضب (4 أعشاب) — +5 هجوم', '', g.herbs >= 4),
      Choice('🌿 اجمع أعشابًا من الحديقة', 'يستهلك طاقة', g.energy >= 1),
      const Choice('🚪 اخرج'),
    ]);
    if (c == 2) {
      g.energy--; final n = rnd(2, 4); g.herbs += n;
      await narr('🌿 جمعت $n أعشاب روحية من حديقة الطائفة.');
    } else if (c == 0 || c == 1) {
      final cost = c == 0 ? 2 : 4; g.herbs -= cost;
      final chance = (55 + g.alchemy * 9 + g.luck * 0.5).clamp(40, 96);
      await narr('⚗️ النار ترقص تحت الفرن… رائحة الدواء تملأ القاعة…');
      await Future.delayed(const Duration(milliseconds: 700));
      if (rng.nextInt(100) < chance) {
        g.alchemy++;
        if (cost == 2) { g.pills += 2; await narr('✨ نجاح! حبتا شفاء بجودة ممتازة. مستوى الكيمياء الآن ${g.alchemy}.'); }
        else { g.atk += 5; await narr('🔥 حبة غضب مثالية! ابتلعتها فورًا: +5 هجوم دائم.'); }
      } else {
        await narr('💥 انفجر الفرن في وجهك! أعشاب محترقة وحاجبان مفقودان. الخيميائي يضحك منذ ساعة.');
        g.hp -= 10; if (g.hp <= 0) g.hp = 20;
      }
    }
    await save();
  }
  Future<void> shop() async {
    setScene('sect', 'elder', 'سوق الطائفة');
    await say('التاجر', 'أهلًا أهلًا! أحجارك ${g.stones}. ماذا تشتري؟');
    final c = await choose([
      Choice('💊 حبة شفاء — 30 حجرًا', '', g.stones >= 30),
      Choice('🔥 حبة غضب (+5 هجوم دائم) — 130', '', g.stones >= 130),
      Choice('🛡️ حبة جلد حديدي (+4 دفاع دائم) — 120', '', g.stones >= 120),
      Choice('🍀 حبة حظ سماوي (+5 حظ) — 160', '', g.stones >= 160),
      Choice('⚔️ سيف اليشم (+8 هجوم سلاح) — 220', '', g.stones >= 220 && g.weapon < 8),
      Choice('🥋 درع السحابة (+7 دفاع درع) — 210', '', g.stones >= 210 && g.armor < 7),
      Choice('🌿 أعشاب روحية ×3 — 45', '', g.stones >= 45),
      const Choice('🚪 اخرج'),
    ]);
    switch (c) {
      case 0: g.stones -= 30; g.pills++; toast('💊 +حبة شفاء'); break;
      case 1: g.stones -= 130; g.atk += 5; toast('🔥 +5 هجوم دائم'); break;
      case 2: g.stones -= 120; g.def += 4; toast('🛡️ +4 دفاع دائم'); break;
      case 3: g.stones -= 160; g.luck += 5; toast('🍀 +5 حظ دائم'); break;
      case 4: g.stones -= 220; g.weapon = 8; toast('⚔️ سيف اليشم لك'); break;
      case 5: g.stones -= 210; g.armor = 7; toast('🥋 درع السحابة لك'); break;
      case 6: g.stones -= 45; g.herbs += 3; toast('🌿 +3 أعشاب'); break;
    }
    await save();
  }
  Future<void> fateLog() async {
    setScene('void', 'none', 'سجل القدر');
    final ev = [
      (3, g.flags.contains('ch2'), 'تحدي لي فنغ أمام الطائفة'),
      (6, g.flags.contains('ch4'), 'بطولة الطائفة — تقنية خطوة الظل'),
      (9, g.flags.contains('ch5'), 'مزاد المدينة — خاتم الخالد يان'),
      (12, g.flags.contains('ch6'), 'ليلة اغتيال يويه تشينغ'),
      (16, g.flags.contains('ch7'), 'موجة وحوش تضرب بوابة الطائفة'),
      (20, g.flags.contains('ch8'), 'عالم سري يفتح خلف الجبل الأسود'),
      (25, false, 'خيانة كبرى: شيخ يبيع الطائفة لطائفة الدم'),
    ];
    final lines = ev.map((e) {
      final st = e.$2 ? '✅ غيّرتَ هذا القدر' : (g.day >= e.$1 ? '🔥 حان وقته!' : '⏳ بعد ${e.$1 - g.day} أيام');
      return '$st — اليوم ${e.$1}: ${e.$3}';
    }).join('\n');
    await sys('سجل القدر — ما تعرفه من حياتك السابقة:\n$lines\n\n⚠️ كلما غيّرتَ حدثًا، انحرف الخط الزمني قليلًا. المعرفة سلاح… لكنها ليست ضمانًا.\n👁️ انكشافك الحالي: ${g.exposure}/100' +
        (g.exposure >= 50 ? ' — عيون تراقبك!' : g.exposure >= 25 ? ' — شائعات بدأت تنتشر' : ' — سرك آمن'));
  }
}

extension Chapters on _GamePageState {
  Future<void> chapter2() async {
    setScene('arena', 'rival', 'ساحة التحدي');
    await narr('📖 الفصل الثاني: تحدي لي فنغ');
    await say('لي فنغ', '${g.name}! أمام الطائفة كلها: إن هزمتني، أعطيك حبة تشي نادرة. وإن خسرت… تزحف خارج الطائفة!');
    await sys('لي فنغ — قوة قتالية تعادل تنقية تشي مرحلة 5. نقطة ضعفه: ركبته اليسرى، إصابة قديمة يخفيها.');
    final c = await choose([
      const Choice('⚔️ اقبل التحدي فورًا', 'الجمهور ينتظر'),
      const Choice('😏 «أضف 100 حجر، وأنا موافق»', 'استفزازه يفقده تركيزه'),
      const Choice('🙇 ارفض وانسحب', 'العار… أم خطة أعمق؟'),
    ]);
    if (c == 2) {
      g.relRival++; g.luck += 2;
      await narr('ضحك الجميع، لكنك رأيت ما لم يروه: الشيخ مو يراقبك باهتمام. الصبر سلاح أيضًا.');
      g.flags.add('ch2'); await save(); return;
    }
    var m = 1 + g.realm * 0.4;
    if (c == 1) {
      m *= 0.85;
      await say('لي فنغ', 'مئة؟! حسنًا أيها المتسول! ستدفع ثمن غرورك!');
      await narr('وجهه احمرّ غضبًا. فقد تركيزه قبل أن تبدأ المبارزة.');
    }
    final res = await battle(Enemy('🥋', 'لي فنغ', 'B+', 'rival', 'arena', 'ساحة التحدي',
        (150 * m).toInt(), (150 * m).toInt(), (21 * m).toInt(), (6 * m).toInt(), 110, 60));
    if (res == 'won') {
      g.stones += 100; g.pills++; g.relElder += 2; g.fame += 10; g.exposure = min(100, g.exposure + 6);
      setScene('arena', 'elder', 'ساحة التحدي');
      await say('الشيخ مو', 'مذهل… ${g.name}، من اليوم أنت تلميذ داخلي. وحبة التشي وحجارة لي فنغ لك.');
      await narr('الجمهور صامت. القمامة التي ضحكوا عليها… أسقطت عبقريهم. +100 حجر وحبة شفاء.');
    } else {
      await narr('سقطت، لكنك نهضت وحدك دون أن تنحني. بعض العيون في الجمهور تغيرت نظرتها إليك.');
      gainXp(40);
    }
    g.flags.add('ch2'); await save();
  }
  Future<void> chapter3() async {
    setScene('cave', 'none', 'الجبل الخلفي — الفجر');
    await narr('📖 الفصل الثالث: كنز الجبل الخلفي');
    await narr('في حياتك السابقة، اليوم اكتشف لي فنغ كهفًا خلف الشلال فيه عشبة التنين الألفية فقفز Realm كاملًا. هذه المرة… وصلت قبله بساعة.');
    await sys('تحذير: حارس الكهف — ثعبان يشم، تصنيف C. العشبة تنضج خلال دقائق.');
    final c = await choose([
      const Choice('🐍 واجه الثعبان وخذ العشبة', 'قتال صعب، مكافأة ضخمة'),
      const Choice('🌿 اخطف العشبة واهرب', 'سرعتك وحظك يقرران'),
      const Choice('🪤 انصب فخًا وانتظر لي فنغ', 'دعه يقاتل الثعبان… ثم خذ كل شيء'),
    ]);
    if (c == 0) {
      final res = await battle(Enemy('🐍', 'ثعبان اليشم', 'C', 'beast', 'cave', 'كهف الشلال', 190, 190, 27, 7, 150, 90));
      if (res == 'won') { g.atk += 8; g.maxHp += 40; g.hp = g.maxHp; await narr('🌿 ابتلعت عشبة التنين! نار ذهبية تجري في عروقك. +8 هجوم، +40 صحة قصوى، وشفاء كامل.'); }
    } else if (c == 1) {
      if (rng.nextInt(100) < 45 + g.spd + g.luck) {
        g.atk += 8; g.maxHp += 40;
        await narr('🌿 خطفتها وانزلقت خلف الشلال والثعبان يصرخ خلفك! +8 هجوم، +40 صحة قصوى.');
      } else {
        g.hp -= 38; g.atk += 8; g.maxHp += 40;
        await narr('🐍 لدغك الثعبان أثناء الهروب! نجوت بالعشبة لكن السم يحرق جسدك. -38 صحة.');
      }
    } else {
      await narr('اختبأت وراقبت لي فنغ يقاتل الثعبان حتى الإنهاك… ثم ظهرت من الظل.');
      setScene('cave', 'rival', 'كهف الشلال');
      await say('لي فنغ', 'أنت؟! كنت هنا طوال الوقت؟! العشبة لي!');
      final cc = await choose([
        const Choice('⚔️ «كانت لك… في حياة أخرى»', 'قاتله وهو منهك'),
        const Choice('🤝 اقسم العشبة معه', 'عدو اليوم قد يكون درع الغد'),
      ]);
      if (cc == 0) {
        final res = await battle(Enemy('🥋', 'لي فنغ المنهك', 'B+', 'rival', 'cave', 'كهف الشلال', 95, 95, 18, 5, 120, 80));
        if (res == 'won') { g.atk += 8; g.maxHp += 40; g.hp = g.maxHp; await narr('🌿 العشبة لك. نظر إليك لي فنغ برعب: «من أنت حقًا؟» +8 هجوم، +40 صحة قصوى.'); }
      } else {
        g.relRival += 3; g.atk += 4; g.maxHp += 20;
        await say('لي فنغ', '…لماذا؟ بعد كل ما فعلته بك؟');
        await narr('أكلتما نصف العشبة. +4 هجوم، +20 صحة. ولأول مرة، ينظر إليك لي فنغ كإنسان لا كقمامة.');
      }
    }
    g.flags.add('ch3'); await save();
  }
  Future<void> chapter4() async {
    setScene('arena', 'elder', 'بطولة الطائفة السنوية');
    await narr('📖 الفصل الرابع: بطولة الطائفة');
    await say('الشيخ مو', 'بطولة هذا العام جائزتها تقنية «خطوة الظل» وحبة نواة. ثلاث مباريات، ولا رحمة.');
    await sys('خصومك بالترتيب: تلميذ متنمر، ثم الأميرة يويه (تخفي قوتها)، ثم… لي فنغ في النهائي إن وصلتما.');
    final foes = [
      Enemy('🥋', 'المتنمر تشاو', 'C', 'bully', 'arena', 'بطولة الطائفة', 130, 130, 20, 5, 80, 50),
      Enemy('👸', 'يويه تشينغ', 'S (مخفي)', 'girl', 'arena', 'بطولة الطائفة', 175, 175, 26, 8, 130, 90),
      Enemy('🥋', 'لي فنغ — النهائي', 'B+', 'rival', 'arena', 'بطولة الطائفة', 230, 230, 32, 10, 200, 160),
    ];
    for (var i = 0; i < foes.length; i++) {
      final f = foes[i];
      if (i == 1) {
        setScene('arena', 'girl', 'نصف النهائي');
        await say('يويه تشينغ', 'لا تتساهل معي… أريد أن أرى قوتك الحقيقية، ${g.name}.');
      }
      final m = 1 + g.realm * 0.35;
      final res = await battle(Enemy(f.icon, f.name, f.rank, f.face, f.scene, f.place,
          (f.hp * m).toInt(), (f.hp * m).toInt(), (f.atk * m).toInt(), (f.def * m).toInt(), f.xp, f.stones));
      if (res != 'won') {
        await narr('خرجت من البطولة في المباراة ${i + 1}. الجمهور يصفق رغم ذلك — لم تعد قمامة في عيونهم.');
        g.fame += 6; g.flags.add('ch4'); await save(); return;
      }
      g.hp = min(g.maxHp, g.hp + (g.maxHp * 0.35).toInt()); g.qi = g.maxQi;
      await narr('💊 عالجك أطباء البطولة بين المباريات.');
    }
    g.spd += 10; g.fame += 25; g.exposure = min(100, g.exposure + 14); g.stones += 200;
    setScene('arena', 'elder', 'منصة التتويج');
    await say('الشيخ مو', 'بطل البطولة: ${g.name}! تقنية خطوة الظل لك، وحبة النواة، ومئتا حجر!');
    await narr('🏆 من قمامة تصنيف F إلى بطل الطائفة. +10 سرعة، +25 شهرة، +200 حجر. لي فنغ ينظر إليك… بخوف هذه المرة.');
    g.flags.add('ch4'); await save();
  }
  Future<void> chapter5() async {
    setScene('night', 'none', 'مدينة الحجر الأزرق — دار المزاد');
    await narr('📖 الفصل الخامس: مزاد المدينة');
    await narr('في حياتك السابقة، بيع هنا خاتم أسود قديم بخمسين حجرًا لشاب مجهول… فصار بعدها إمبراطورًا. داخل الخاتم روح خالد نائمة.');
    await sys('الخاتم الأسود — القطعة رقم 7 في المزاد. أحجارك الحالية: ${g.stones}. منافسك المتوقع: ابن عائلة غنية مغرور.');
    await say('المزايد', 'القطعة السابعة: خاتم قديم من مقبرة مجهولة! نبدأ بخمسين حجرًا!');
    var price = 50;
    while (true) {
      final c = await choose([
        Choice('🙋 ارفع إلى ${price + 30}', 'أحجارك: ${g.stones}', g.stones >= price + 30),
        const Choice('😏 تظاهر بعدم الاهتمام', 'دع الغني يملّ… مخاطرة'),
        const Choice('🚪 انسحب من المزاد'),
      ]);
      if (c == 2) {
        await narr('غادرت… والخاتم يذهب لغيرك. بعض الفرص لا تعود مرتين، حتى لمن عاد بالزمن.');
        g.flags.add('ch5'); await save(); return;
      }
      if (c == 1) {
        if (rng.nextDouble() < 0.55) { await narr('تثاءب ابن العائلة وانسحب. «خردة لا تستحق».'); break; }
        price += 60;
        await narr('رفع السعر إلى $price وهو يبتسم لك باستفزاز!');
        if (g.stones < price + 30) {
          await narr('لا تملك ما يكفي للمنافسة… يفوز بالخاتم وهو يضحك.');
          g.flags.add('ch5'); await save(); return;
        }
        continue;
      }
      price += 30;
      if (price >= 170 || rng.nextDouble() < 0.4) { await narr('«بيع! للشاب في الخلف!»'); break; }
      price += rnd(20, 50);
      await narr('ابن العائلة يرفع إلى $price دون أن يرمش. القاعة كلها تنظر إليكما.');
      if (g.stones < price + 30) {
        await narr('جيبك فارغ بالمقارنة… يفوز بالخاتم.');
        g.flags.add('ch5'); await save(); return;
      }
    }
    g.stones -= price; g.flags.add('ring'); g.luck += 8; g.atk += 6;
    await narr('💍 الخاتم في إصبعك… وصوت عجوز يهمس في عقلك: «أخيرًا… وريث يستحق. أنا الخالد يان، وسأعلمك ما لا تعلمه الطوائف». +8 حظ، +6 هجوم.');
    await sys('تم فتح: إرشاد الخالد يان — خبرة التدريب +50% من الآن.');
    g.flags.add('ch5'); await save();
  }
  Future<void> chapter6() async {
    setScene('night', 'girl', 'جناح يويه تشينغ — منتصف الليل');
    await narr('📖 الفصل السادس: ليلة الخيانة');
    await narr('في حياتك السابقة، في هذه الليلة بالذات، هاجم قتلةٌ مأجورون جناح يويه تشينغ. ماتت وهي تحمي تلاميذ صغارًا. لن يتكرر هذا.');
    await sys('ثلاثة قتلة يقتربون. قائدهم تصنيف A-. يويه تشينغ نائمة. قرارك؟');
    final c = await choose([
      const Choice('🌌 اهجم عليهم من الظل أولًا', 'عنصر المفاجأة لك'),
      const Choice('🔔 أيقظ الطائفة كلها', 'أمان أكبر، لكن القتلة قد يهربون'),
      const Choice('🛡️ قف بجسدك أمام بابها', 'كما وقفت هي أمامك يومًا'),
    ]);
    var m = 1.0;
    if (c == 0) { m = 0.8; await narr('شقّ الفراغ يفتح في ظهر أول قاتل قبل أن يصرخ!'); }
    if (c == 1) { m = 0.9; g.relElder += 2; await narr('أجراس الطائفة تدق! الشيوخ يهرعون، والقتلة يرتبكون.'); }
    if (c == 2) { g.relGirl += 3; await narr('تفتح الباب فتجدك واقفًا كالجبل. «${g.name}…؟» عيناها تتسعان.'); }
    final res = await battle(Enemy('🗡️', 'قائد القتلة', 'A-', 'bully', 'night', 'جناح يويه تشينغ',
        (260 * m * (1 + g.realm * 0.3)).toInt(), (260 * m * (1 + g.realm * 0.3)).toInt(),
        (36 * m).toInt(), 12, 240, 200));
    if (res == 'won') {
      g.fame += 30; g.exposure = min(100, g.exposure + 12); g.relGirl += 3;
      setScene('night', 'girl', 'تحت القمر');
      await say('يويه تشينغ', 'كيف عرفت؟ كيف كنت هنا في اللحظة المناسبة بالضبط؟');
      await choose([
        const Choice('🌙 «سأخبرك يومًا… حين أستطيع»', 'الحقيقة أثقل من أن تُقال الآن'),
        const Choice('😏 «حدس البطل»', 'ابتسامة تخفي عشر سنوات من الألم'),
      ]);
      await narr('تنظر إليك طويلًا تحت القمر، ثم تبتسم: «إذن سأنتظر ذلك اليوم… بجانبك». +30 شهرة.');
      if (g.pet.isEmpty) {
        g.pet = 'ذئب القمر الصغير'; g.petLvl = 1;
        await narr('🐾 من بين الأنقاض يخرج جرو ذئب فضي صغير يتشبث بثوبك. حصلت على رفيق روحي: ذئب القمر الصغير! سيساعدك في القتال.');
      }
    } else {
      await narr('نجت يويه تشينغ بفضل تدخل الشيوخ، لكنك سقطت جريحًا. وهي تزورك كل يوم حتى شفيت.');
      g.relGirl += 2;
    }
    g.flags.add('ch6'); await save();
  }
  Future<void> chapter7() async {
    setScene('arena', 'elder', 'بوابة الطائفة — الفجر');
    await narr('📖 الفصل السابع: موجة الوحوش');
    await narr('في حياتك السابقة، دمرت موجة وحوش بوابة الطائفة وقتلت عشرات التلاميذ. هذه المرة تعرف الموعد… لكن من يصدق قمامة تصنيف F؟');
    final c = await choose([
      const Choice('🪤 انصب الفخاخ بنفسك ليلًا', 'بدون إذن أحد'),
      const Choice('👴 أقنع الشيخ مو بالدليل', 'أخبره بتفاصيل لا يعرفها إلا من عاشها'),
      const Choice('⚔️ قف عند البوابة وحدك', 'حين يرونك تقاتل، سيصدقون'),
    ]);
    var m = 1.0;
    if (c == 0) { m = 0.75; await narr('عملت طوال الليل: حفر، سهام، زيت مشتعل. الفجر يقترب… والأرض تهتز.'); }
    if (c == 1) {
      g.relElder += 3; g.exposure = min(100, g.exposure + 10); m = 0.85;
      await say('الشيخ مو', 'كيف تعرف عدد الوحوش واتجاهها؟! …لا تجب. أصدقك. أيقظوا الطائفة!');
    }
    if (c == 2) { g.fame += 15; await narr('وقفت وحدك عند البوابة وسيفك في يدك. التلاميذ يتهامسون: «جنّ؟» ثم سمعوا الزئير.'); }
    final res = await battle(Enemy('🐲', 'ملك وحوش الموجة', 'A', 'dragon', 'arena', 'بوابة الطائفة',
        (380 * m * (1 + g.realm * 0.3)).toInt(), (380 * m * (1 + g.realm * 0.3)).toInt(),
        (44 * m).toInt(), 15, 340, 300));
    if (res == 'won') {
      g.fame += 40; g.exposure = min(100, g.exposure + 15); g.relElder += 3;
      setScene('sect', 'elder', 'ساحة الطائفة');
      await say('الشيخ مو', 'أنقذت الطائفة يا ${g.name}. من اليوم: أنت وريث الطائفة.');
      await narr('🏆 التلاميذ الذين ضحكوا عليك يهتفون باسمك. +40 شهرة. لكن في الظل، عيون طائفة الدم سجلت اسمك.');
    } else {
      await narr('صمدت الطائفة بفضل تحذيرك، رغم سقوطك. البوابة نجت… وأنت صرت أسطورة جريحة.');
      g.fame += 20;
    }
    g.flags.add('ch7'); await save();
  }
  Future<void> chapter8() async {
    setScene('void', 'none', 'الجبل الأسود — بوابة العالم السري');
    await narr('📖 الفصل الثامن: العالم السري');
    await narr('بوابة تفتح مرة كل مئة عام. في حياتك السابقة دخلها لي فنغ وخرج بتقنية قلبت موازين القارة. هذه المرة… أنت أول من يقف أمامها.');
    await sys('تحذير: الزمن داخل العالم السري مضطرب. بيانات المستقبل غير موثوقة هنا. حارس البوابة: تنين عتيق، تصنيف S.');
    final c = await choose([
      const Choice('🐉 واجه التنين الحارس', 'قوة ضد قوة'),
      const Choice('🗣️ خاطبه باسمه القديم', 'تعرفه من حياتك السابقة: «أو لو»'),
      const Choice('🌌 اشقق الفراغ واعبر من جانبه', 'سرعتك وقدرتك على المحك'),
    ]);
    if (c == 1) {
      setScene('void', 'dragon', 'بوابة العالم السري');
      await say('أو لو التنين', 'من نطق اسمي؟! لم يسمعه بشر منذ ألف عام… أنت لست من هذا الزمن، أيها الصغير.');
      await narr('ضحك التنين حتى اهتز الجبل، وفتح لك البوابة بنفسه. «ادخل. الوراثة تنتظر من يعرف أكثر مما يجب».');
      g.luck += 6;
    } else if (c == 2) {
      if (rng.nextInt(100) < 40 + g.spd + g.luck) {
        await narr('🌌 شققت الفراغ وعبرت قبل أن يغلق التنين فكيه! قلبه يدق خلفك كالطبل.');
      } else {
        await narr('أمسك بك مخلبه! لا عبور إلا بالقتال.');
        final res = await battle(Enemy('🐉', 'أو لو التنين', 'S', 'dragon', 'void', 'بوابة العالم السري', 520, 520, 55, 20, 500, 400));
        if (res != 'won') { await narr('ألقى بك التنين خارج الجبل. البوابة تغلق… وفرصتك معها.'); g.flags.add('ch8'); await save(); return; }
      }
    } else {
      final res = await battle(Enemy('🐉', 'أو لو التنين', 'S', 'dragon', 'void', 'بوابة العالم السري', 520, 520, 55, 20, 500, 400));
      if (res != 'won') { await narr('ألقى بك التنين خارج الجبل. البوابة تغلق… وفرصتك معها.'); g.flags.add('ch8'); await save(); return; }
    }
    setScene('void', 'hero', 'داخل العالم السري');
    await narr('داخل العالم السري، ثلاثة أبواب حجرية وروح عتيقة تطفو فوقها: «اختر وراثتك يا وريث الفراغ».');
    await sys('تحذير: أحد الأبواب كذبة. الروح نفسها تخفي شيئًا.');
    final door = await choose([
      const Choice('⚔️ باب السيف', 'قوة فورية عظمى'),
      const Choice('🧠 باب العقل', 'معرفة وتقنيات قديمة'),
      const Choice('❤️ باب القلب', 'حماية من تحب'),
      const Choice('👁️ افحص الأبواب بالنظام', 'لا تثق بالروح'),
    ]);
    if (door == 3) {
      await sys('باب السيف: فخ روحي يسرق جسدك. باب العقل: حقيقي. باب القلب: حقيقي، وثمنه مؤجل.');
      final d2 = await choose([
        const Choice('🧠 باب العقل', 'المعرفة أولًا'),
        const Choice('❤️ باب القلب', 'من تحب أولًا'),
      ]);
      if (d2 == 0) { g.atk += 12; g.luck += 5; await narr('🧠 مكتبة ألف عام تنصب في عقلك. +12 هجوم، +5 حظ، وتقنيات لا تعرفها الطوائف.'); }
      else { g.maxHp += 80; g.hp = g.maxHp; g.def += 8; await narr('❤️ درع قلب سماوي يسكن صدرك. +80 صحة قصوى، +8 دفاع. من يقترب ممن تحب… سيندم.'); }
    } else if (door == 0) {
      g.hp = (g.maxHp * 0.3).toInt(); g.atk += 16; g.exposure = min(100, g.exposure + 20);
      await narr('⚔️ السيف يلتهم جزءًا من روحك مقابل قوته! +16 هجوم، لكن عينيك صارتا حمراوين… والروح تضحك في الظل.');
    } else if (door == 1) {
      g.atk += 12; g.luck += 5;
      await narr('🧠 مكتبة ألف عام تنصب في عقلك. +12 هجوم، +5 حظ.');
    } else {
      g.maxHp += 80; g.hp = g.maxHp; g.def += 8;
      await narr('❤️ درع قلب سماوي يسكن صدرك. +80 صحة قصوى، +8 دفاع.');
    }
    await sys('نهاية الفصول الحالية. الخيانة الكبرى تقترب في اليوم 25… واصل الصعود أيها المُصنِّف.');
    g.flags.add('ch8'); await save();
  }
}
