part of '../main.dart';
// مشهد مرسوم برمجيًا بهوية Stitch: جبال ضبابية، قمر، حجر تصنيف متوهج،
 // جزيئات تشي صاعدة، وظل مزارع — بلا صور خارجية
class SceneHeader extends StatelessWidget {
  final String caption;
  const SceneHeader({super.key, required this.caption});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(children: [
          SizedBox(height: 190, width: double.infinity,
              child: CustomPaint(painter: _ScenePainter())),
          Positioned(bottom: 10, right: 12, child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(color: Colors.black.withOpacity(0.55),
                border: Border.all(color: gold.withOpacity(0.6)),
                borderRadius: BorderRadius.circular(999)),
            child: Text(caption, style: const TextStyle(color: gold, fontSize: 12.5)),
          )),
        ]),
      );
}
class _ScenePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xFF1B1440), Color(0xFF2C1E5E), Color(0xFF4A2C6E), Color(0xFF120E24)]).createShader(rect));
    // قمر وهالة
    final moon = Offset(size.width * 0.82, size.height * 0.26);
    canvas.drawCircle(moon, 52, Paint()..color = const Color(0xFFFFE9A8).withOpacity(0.16));
    canvas.drawCircle(moon, 30, Paint()..color = const Color(0xFFFFF6D8));
    canvas.drawCircle(moon + const Offset(11, -7), 25, Paint()..color = const Color(0xFFE8D9A8).withOpacity(0.5));
    // نجوم
    final starRng = Random(7);
    for (var i = 0; i < 70; i++) {
      canvas.drawCircle(Offset(starRng.nextDouble() * size.width, starRng.nextDouble() * size.height * 0.55),
          starRng.nextDouble() * 1.6 + 0.4, Paint()..color = Colors.white.withOpacity(0.75));
    }
    // جبال طبقتين
    void mountains(double base, double amp, Color color, double seed) {
      final path = Path()..moveTo(0, size.height);
      for (var i = 0; i <= 7; i++) {
        path.lineTo(size.width * i / 7, size.height * base - amp * (0.5 + 0.5 * sin(seed + i * 1.6)));
      }
      path.lineTo(size.width, size.height); path.close();
      canvas.drawPath(path, Paint()..color = color);
    }
    mountains(0.8, size.height * 0.42, const Color(0x991A2340), 1.2);
    mountains(0.96, size.height * 0.3, const Color(0xE6080C18), 4.0);
    // حجر التصنيف المتوهج
    final cx = size.width * 0.5, baseY = size.height * 0.97, stoneH = size.height * 0.62;
    canvas.drawCircle(Offset(cx, baseY - stoneH * 0.55), stoneH * 0.55,
        Paint()..color = const Color(0xFFB18CFF).withOpacity(0.22));
    final stone = Path()
      ..moveTo(cx - stoneH * 0.2, baseY)
      ..quadraticBezierTo(cx - stoneH * 0.26, baseY - stoneH * 0.7, cx, baseY - stoneH)
      ..quadraticBezierTo(cx + stoneH * 0.26, baseY - stoneH * 0.7, cx + stoneH * 0.2, baseY)
      ..close();
    canvas.drawPath(stone, Paint()..color = const Color(0xFF2A2440));
    canvas.drawPath(stone, Paint()..color = gold.withOpacity(0.55)
      ..style = PaintingStyle.stroke..strokeWidth = 1.6);
    // شقوق متوهجة
    final crack = Paint()..color = const Color(0xFFD9B45B)..strokeWidth = 2.2
      ..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
    canvas.drawPath(Path()..moveTo(cx, baseY - stoneH * 0.92)
      ..lineTo(cx - stoneH * 0.07, baseY - stoneH * 0.6)
      ..lineTo(cx + stoneH * 0.05, baseY - stoneH * 0.38)
      ..lineTo(cx - stoneH * 0.03, baseY - stoneH * 0.12), crack);
    // جزيئات تشي
    final prng = Random(42);
    for (var i = 0; i < 36; i++) {
      canvas.drawCircle(Offset(prng.nextDouble() * size.width, prng.nextDouble() * size.height),
          1 + prng.nextDouble() * 2.2,
          Paint()..color = (i.isEven ? gold : const Color(0xFF3DDC97)).withOpacity(0.8));
    }
    // ظل المزارع
    final hx = cx - stoneH * 0.52, hy = baseY;
    final robe = Paint()..color = const Color(0xFF05070D);
    canvas.drawPath(Path()..moveTo(hx, hy - stoneH * 0.42)
      ..quadraticBezierTo(hx - 16, hy - stoneH * 0.2, hx - 13, hy)
      ..lineTo(hx + 13, hy)
      ..quadraticBezierTo(hx + 16, hy - stoneH * 0.2, hx, hy - stoneH * 0.42)..close(), robe);
    canvas.drawCircle(Offset(hx, hy - stoneH * 0.48), 8.5, robe);
    canvas.drawCircle(Offset(hx, hy - stoneH * 0.58), 4, robe);
  }
  @override
  bool shouldRepaint(_ScenePainter old) => false;
}
// بطاقة مزخرفة بزوايا ذهبية
class OrnateCard extends StatelessWidget {
  final Widget child;
  const OrnateCard({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft,
              colors: [Color(0xFF182238), Color(0xFF101828)]),
          border: Border.all(color: gold.withOpacity(0.45), width: 1.2),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.45), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: child,
      );
}
