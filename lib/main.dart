import 'package:flutter/material.dart';

import 'agent_service.dart';
import 'chat_screen.dart';
import 'models.dart';
import 'notes_screen.dart';
import 'settings_screen.dart';
import 'storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartAgentApp());
}

class SmartAgentApp extends StatefulWidget {
  const SmartAgentApp({super.key});

  @override
  State<SmartAgentApp> createState() => _SmartAgentAppState();
}

class _SmartAgentAppState extends State<SmartAgentApp> {
  final AgentStorage _storage = AgentStorage();
  late final AgentService _agentService;

  bool _loading = true;
  AgentSettings _settings = const AgentSettings();
  List<ChatSession> _sessions = [];
  List<AgentNote> _notes = [];
  String _activeSessionId = '';
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _agentService = AgentService(
      storage: _storage,
      onNotesChanged: _reloadNotes,
    );
    _loadInitialData();
  }

  @override
  void dispose() {
    _agentService.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    final loadedSettings = await _storage.loadSettings();
    final loadedNotes = await _storage.loadNotes();
    var loadedSessions = await _storage.loadSessions();

    if (loadedSessions.isEmpty) {
      loadedSessions = [
        ChatSession(
          id: AgentStorage.generateId(),
          title: 'محادثة جديدة',
          personaId: loadedSettings.personaId,
          updatedAt: DateTime.now(),
        ),
      ];
      await _storage.saveSessions(loadedSessions);
    }

    if (!mounted) return;
    setState(() {
      _settings = loadedSettings;
      _notes = loadedNotes;
      _sessions = loadedSessions;
      _activeSessionId = loadedSessions.first.id;
      _loading = false;
    });
  }

  Future<void> _reloadNotes() async {
    final fresh = await _storage.loadNotes();
    if (!mounted) return;
    setState(() => _notes = fresh);
  }

  Future<void> _updateSettings(AgentSettings next) async {
    setState(() => _settings = next);
    await _storage.saveSettings(next);
  }

  Future<void> _updateSessions(List<ChatSession> next) async {
    setState(() => _sessions = next);
    await _storage.saveSessions(next);
  }

  Future<void> _updateNotes(List<AgentNote> next) async {
    setState(() => _notes = next);
    await _storage.saveNotes(next);
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          initialSettings: _settings,
          agentService: _agentService,
          onSave: _updateSettings,
        ),
      ),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F766E),
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'وكيل الذكاء',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: _settings.darkMode ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: _loading
          ? Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 14),
                    const Text('جاري تحميل وكيل الذكاء...'),
                  ],
                ),
              ),
            )
          : Scaffold(
              body: IndexedStack(
                index: _tabIndex,
                children: [
                  ChatScreen(
                    settings: _settings,
                    sessions: _sessions,
                    activeSessionId: _activeSessionId,
                    agentService: _agentService,
                    onUpdateSettings: _updateSettings,
                    onUpdateSessions: _updateSessions,
                    onSelectSession: (id) => setState(() => _activeSessionId = id),
                    onOpenSettings: _openSettings,
                  ),
                  NotesScreen(
                    notes: _notes,
                    onUpdateNotes: _updateNotes,
                  ),
                ],
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: _tabIndex,
                onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.chat_bubble_outline),
                    selectedIcon: Icon(Icons.auto_awesome),
                    label: 'الوكيل',
                  ),
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: _notes.isNotEmpty,
                      label: Text('${_notes.length}'),
                      child: const Icon(Icons.note_alt),
                    ),
                    label: 'الملاحظات',
                  ),
                ],
              ),
            ),
    );
  }
}
