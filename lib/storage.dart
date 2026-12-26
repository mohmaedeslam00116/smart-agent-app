import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class AgentStorage {
  static const String _settingsKey = 'smart_agent_settings_v1';
  static const String _sessionsKey = 'smart_agent_sessions_v1';
  static const String _notesKey = 'smart_agent_notes_v1';
  static const String _codeKey = 'smart_agent_code_v1';

  static int _idCounter = 0;

  static String generateId() {
    _idCounter += 1;
    return '${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  Future<AgentSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) {
      return const AgentSettings();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AgentSettings.fromJson(decoded);
      }
    } catch (_) {
      // Fallback to defaults if corrupted.
    }
    return const AgentSettings();
  }

  Future<void> saveSettings(AgentSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  Future<List<ChatSession>> loadSessions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionsKey);
    if (raw == null || raw.isEmpty) {
      return [];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(ChatSession.fromJson)
            .toList();
      }
    } catch (_) {
      // Return empty list on corrupt storage.
    }
    return [];
  }

  Future<void> saveSessions(List<ChatSession> sessions) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = sessions.take(40).map((s) => s.toJson()).toList();
    await prefs.setString(_sessionsKey, jsonEncode(trimmed));
  }

  Future<List<AgentNote>> loadNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_notesKey);
    if (raw == null || raw.isEmpty) {
      return [];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(AgentNote.fromJson)
            .toList();
      }
    } catch (_) {
      // Return empty list on corrupt storage.
    }
    return [];
  }

  Future<void> saveNotes(List<AgentNote> notes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _notesKey,
      jsonEncode(notes.map((n) => n.toJson()).toList()),
    );
  }

  Future<List<CodeSnippet>> loadCodeSnippets() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_codeKey);
    if (raw == null || raw.isEmpty) {
      return [];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(CodeSnippet.fromJson)
            .toList();
      }
    } catch (_) {
      // تجاهل التخزين التالف وأعد قائمة فارغة.
    }
    return [];
  }

  Future<void> saveCodeSnippets(List<CodeSnippet> snippets) async {
    final prefs = await SharedPreferences.getInstance();
    // نحتفظ بأحدث 150 مقتطفاً فقط لضبط حجم التخزين.
    final trimmed = snippets.take(150).map((s) => s.toJson()).toList();
    await prefs.setString(_codeKey, jsonEncode(trimmed));
  }
}
