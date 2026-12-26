import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/events.dart';

void main() => runApp(const XuanhuanApp());
final rng = Random();
int rnd(int a, int b) => a + rng.nextInt(b - a + 1);
const gold = Color(0xFFD9B45B), paper = Color(0xFFF1E7D0), muted = Color(0xFF9AA7BD);
const ink = Color(0xFF0A0E16), panel = Color(0xFF131B2A), borderC = Color(0xFF2C3A55);

part 'core/constants.dart';
part 'models/life.dart';
part 'engine/game_state.dart';
part 'ui/screens.dart';
part 'ui/scene_painter.dart';
part 'systems/duels.dart';
part 'systems/characters.dart';
part 'systems/story_arcs.dart';
part 'systems/cultivation.dart';
part 'systems/story_engine.dart';
part 'systems/emergent.dart';
part 'systems/world_ai.dart';
part 'systems/phase3.dart';
part 'systems/achievements.dart';
part 'systems/memory_rumor.dart';
part 'systems/deep.dart';
part 'data/events2.dart';
part 'data/events3.dart';
part 'data/chapters.dart';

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

