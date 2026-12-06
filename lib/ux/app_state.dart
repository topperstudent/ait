import 'dart:io';
import 'package:flutter/foundation.dart';
import 'task_state.dart';
import '../services/settings_persistence_service.dart';
import '../services/desktop_window_service.dart';

enum AppViewMode {
  expandedChat,
  floatingAssistant,
  taskExecution,
  settings,
}

enum AccentPreset {
  emeraldCyan,
  mauveViolet,
  warmAmber,
}

class ChatMessage {
  final String id;
  final String sender; // 'user' or 'ait'
  final String text;
  final DateTime timestamp;
  final TaskModel? associatedTask;
  final bool isVoiceMessage;
  final String? actionPath;

  ChatMessage({
    required this.id,
    required this.sender,
    required this.text,
    DateTime? timestamp,
    this.associatedTask,
    this.isVoiceMessage = false,
    this.actionPath,
  }) : timestamp = timestamp ?? DateTime.now();
}

class ChatSession {
  final String id;
  String title;
  final DateTime createdAt;
  final List<ChatMessage> messages;

  ChatSession({
    required this.id,
    required this.title,
    required this.messages,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
}

class ProjectEntry {
  final String name;
  final String path;
  final String kind; // 'flutter' | 'workspace' | 'folder'

  const ProjectEntry({
    required this.name,
    required this.path,
    this.kind = 'folder',
  });
}

class AppStateNotifier extends ChangeNotifier {
  final TaskStateNotifier taskStateNotifier;
  final DesktopWindowService? desktopWindowService;

  AppViewMode _viewMode = AppViewMode.expandedChat;
  AppViewMode get viewMode => _viewMode;

  // Voice & Win+H Dictation UX
  bool _isListening = false;
  bool get isListening => _isListening;
  bool _isTranscribing = false;
  bool get isTranscribing => _isTranscribing;
  bool _isSpeaking = false;
  bool get isSpeaking => _isSpeaking;
  bool _micAvailable = true;
  bool get micAvailable => _micAvailable;
  String _micDeviceName = 'Windows Microphone';
  String get micDeviceName => _micDeviceName;
  String? _voiceStatusBanner;
  String? get voiceStatusBanner => _voiceStatusBanner;
  double _audioLevel = 0.0;
  double get audioLevel => _audioLevel;
  String _recognizedText = '';
  String get recognizedText => _recognizedText;
  bool _hasPendingTranscript = false;
  bool get hasPendingTranscript => _hasPendingTranscript;

  // Win+H style "Speak & Type into Active PC Window" toggle
  bool _dictateToCursor = false;
  bool get dictateToCursor => _dictateToCursor;

  // Confirmation state
  Map<String, dynamic>? _pendingConfirmation;
  Map<String, dynamic>? get pendingConfirmation => _pendingConfirmation;

  // Settings (persisted)
  String _claudeApiKey = '';
  String get claudeApiKey => _claudeApiKey;

  String _claudeModel = 'claude-3-5-sonnet-20241022';
  String get claudeModel => _claudeModel;

  String _approvedBasePath = '';
  String get approvedBasePath => _approvedBasePath.isNotEmpty
      ? _approvedBasePath
      : '${Platform.environment['USERPROFILE'] ?? 'C:\\Users'}\\Desktop';

  bool _requireConfirmationOnOverwrite = true;
  bool get requireConfirmationOnOverwrite => _requireConfirmationOnOverwrite;

  bool _voiceActivationEnabled = true;
  bool get voiceActivationEnabled => _voiceActivationEnabled;

  bool _wakeWordEnabled = true;
  bool get wakeWordEnabled => _wakeWordEnabled;

  bool _ttsEnabled = true;
  bool get ttsEnabled => _ttsEnabled;

  int _ttsRate = 185;
  int get ttsRate => _ttsRate;

  bool _autoLaunchOnStartup = false;
  bool get autoLaunchOnStartup => _autoLaunchOnStartup;

  bool _startInFloatingMode = false;
  bool get startInFloatingMode => _startInFloatingMode;

  bool _minimizeToTrayOnClose = true;
  bool get minimizeToTrayOnClose => _minimizeToTrayOnClose;

  bool _useFirebaseProxy = false;
  bool get useFirebaseProxy => _useFirebaseProxy;

  // Appearance settings
  AccentPreset _accentPreset = AccentPreset.emeraldCyan;
  AccentPreset get accentPreset => _accentPreset;

  double _glassIntensity = 0.85;
  double get glassIntensity => _glassIntensity;

  double _orbSpeed = 1.0;
  double get orbSpeed => _orbSpeed;

  // Sessions & Projects
  final List<ChatSession> _sessions = [];
  int _activeSessionIndex = 0;

  List<ChatSession> get sessions => List.unmodifiable(_sessions);
  int get activeSessionIndex => _activeSessionIndex;
  ChatSession get activeSession => _sessions[_activeSessionIndex];
  List<ChatMessage> get messages => List.unmodifiable(activeSession.messages);
  List<String> get chatHistory => _sessions.map((s) => s.title).toList();

  final List<ProjectEntry> _projects = [];
  List<ProjectEntry> get projects => List.unmodifiable(_projects);

  AppStateNotifier({
    required this.taskStateNotifier,
    this.desktopWindowService,
  }) {
    _loadPersistedSettings();
    _initDefaultProjects();
    _createInitialSession();
    taskStateNotifier.eventStream.listen(_onExecutionEvent);
  }

  void _initDefaultProjects() {
    final user = Platform.environment['USERPROFILE'] ?? 'C:\\Users';
    _projects.addAll([
      ProjectEntry(
        name: 'ait_desktopmode',
        path: Directory.current.path,
        kind: 'flutter',
      ),
      ProjectEntry(
        name: 'Desktop Workspace',
        path: '$user\\Desktop',
        kind: 'workspace',
      ),
      ProjectEntry(
        name: 'Documents',
        path: '$user\\Documents',
        kind: 'folder',
      ),
    ]);
  }

  void _createInitialSession() {
    _sessions.add(
      ChatSession(
        id: 'session-initial',
        title: 'AIT Command Center',
        messages: [
          ChatMessage(
            id: 'msg-welcome',
            sender: 'ait',
            text:
                'Ready on Windows Desktop. Say **"AIT"** or **"Hey AIT"**, press `Ctrl+Shift+Space` anywhere for Win+H-style voice control, or type a command below.',
          ),
        ],
      ),
    );
    _activeSessionIndex = 0;
  }

  void _loadPersistedSettings() {
    final saved = SettingsPersistenceService.loadSettings();
    if (saved.isEmpty) return;

    _claudeApiKey = saved['claudeApiKey']?.toString() ?? '';
    _claudeModel =
        saved['claudeModel']?.toString() ?? 'claude-3-5-sonnet-20241022';
    _approvedBasePath = saved['approvedBasePath']?.toString() ?? '';
    _requireConfirmationOnOverwrite =
        saved['requireConfirmationOnOverwrite'] as bool? ?? true;
    _voiceActivationEnabled =
        saved['voiceActivationEnabled'] as bool? ?? true;
    _wakeWordEnabled = saved['wakeWordEnabled'] as bool? ?? true;
    _ttsEnabled = saved['ttsEnabled'] as bool? ?? true;
    _ttsRate = (saved['ttsRate'] as num?)?.toInt() ?? 185;
    _autoLaunchOnStartup = saved['autoLaunchOnStartup'] as bool? ?? false;
    _startInFloatingMode = saved['startInFloatingMode'] as bool? ?? false;
    _minimizeToTrayOnClose =
        saved['minimizeToTrayOnClose'] as bool? ?? true;
    _useFirebaseProxy = saved['useFirebaseProxy'] as bool? ?? false;
    _dictateToCursor = saved['dictateToCursor'] as bool? ?? false;

    final accentName = saved['accentPreset']?.toString();
    if (accentName != null) {
      for (final p in AccentPreset.values) {
        if (p.name == accentName) _accentPreset = p;
      }
    }
    _glassIntensity = (saved['glassIntensity'] as num?)?.toDouble() ?? 0.85;
    _orbSpeed = (saved['orbSpeed'] as num?)?.toDouble() ?? 1.0;

    if (_startInFloatingMode) {
      _viewMode = AppViewMode.floatingAssistant;
    }
  }

  void _savePersistedSettings() {
    SettingsPersistenceService.saveSettings({
      'claudeApiKey': _claudeApiKey,
      'claudeModel': _claudeModel,
      'approvedBasePath': _approvedBasePath,
      'requireConfirmationOnOverwrite': _requireConfirmationOnOverwrite,
      'voiceActivationEnabled': _voiceActivationEnabled,
      'wakeWordEnabled': _wakeWordEnabled,
      'ttsEnabled': _ttsEnabled,
      'ttsRate': _ttsRate,
      'autoLaunchOnStartup': _autoLaunchOnStartup,
      'startInFloatingMode': _startInFloatingMode,
      'minimizeToTrayOnClose': _minimizeToTrayOnClose,
      'useFirebaseProxy': _useFirebaseProxy,
      'dictateToCursor': _dictateToCursor,
      'accentPreset': _accentPreset.name,
      'glassIntensity': _glassIntensity,
      'orbSpeed': _orbSpeed,
    });
  }

  void setViewMode(AppViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    notifyListeners();

    if (desktopWindowService != null) {
      if (mode == AppViewMode.floatingAssistant) {
        desktopWindowService!.setWindowMode('floating');
      } else if (mode == AppViewMode.taskExecution) {
        desktopWindowService!.setWindowMode('floatingTask');
      } else {
        desktopWindowService!.setWindowMode('expanded');
      }
    }
  }

  void toggleFloatingMode() {
    if (_viewMode == AppViewMode.floatingAssistant ||
        _viewMode == AppViewMode.taskExecution) {
      setViewMode(AppViewMode.expandedChat);
    } else {
      setViewMode(AppViewMode.floatingAssistant);
    }
  }

  void selectSession(int index) {
    if (index < 0 || index >= _sessions.length) return;
    _activeSessionIndex = index;
    notifyListeners();
  }

  void deleteSession(int index) {
    if (_sessions.length <= 1) {
      clearMessages();
      return;
    }
    _sessions.removeAt(index);
    if (_activeSessionIndex >= _sessions.length) {
      _activeSessionIndex = _sessions.length - 1;
    }
    notifyListeners();
  }

  void clearMessages() {
    final newSession = ChatSession(
      id: 'session-${DateTime.now().millisecondsSinceEpoch}',
      title: 'New Chat ${_sessions.length + 1}',
      messages: [
        ChatMessage(
          id: 'msg-new-${DateTime.now().millisecondsSinceEpoch}',
          sender: 'ait',
          text:
              'New conversation started. Say **"AIT"** or type a PC command.',
        ),
      ],
    );
    _sessions.insert(0, newSession);
    _activeSessionIndex = 0;
    notifyListeners();
  }

  void setActiveProjectWorkspace(ProjectEntry project) {
    _approvedBasePath = project.path;
    _savePersistedSettings();
    addMessage(
      ChatMessage(
        id: 'msg-proj-${DateTime.now().millisecondsSinceEpoch}',
        sender: 'ait',
        text: 'Workspace switched to **${project.name}** (`${project.path}`).',
      ),
    );
    notifyListeners();
  }

  void addCustomProject(String name, String path) {
    if (name.trim().isEmpty || path.trim().isEmpty) return;
    _projects.add(ProjectEntry(name: name.trim(), path: path.trim()));
    _approvedBasePath = path.trim();
    _savePersistedSettings();
    notifyListeners();
  }

  // Voice UX state updates (driven by PythonCompanionService)
  void setMicReady({required bool available, String? device, String? error}) {
    _micAvailable = available;
    if (device != null && device.isNotEmpty) _micDeviceName = device;
    if (!available && error != null) {
      _voiceStatusBanner = error;
    }
    notifyListeners();
  }

  void startVoiceListening() {
    _isListening = true;
    _isTranscribing = false;
    _voiceStatusBanner = _dictateToCursor
        ? 'Win+H Dictation: Speak to type into active window...'
        : 'Listening... Speak your command clearly';
    notifyListeners();
  }

  void setTranscribing(bool transcribing) {
    _isTranscribing = transcribing;
    if (transcribing) {
      _isListening = false;
      _voiceStatusBanner = 'Recognizing speech...';
    }
    notifyListeners();
  }

  void stopVoiceListening({bool submit = false}) {
    _isListening = false;
    _isTranscribing = false;
    _audioLevel = 0.0;
    if (!submit && !_hasPendingTranscript) {
      _voiceStatusBanner = null;
    }
    notifyListeners();
  }

  void updateAudioLevel(double level) {
    _audioLevel = level.clamp(0.0, 1.0);
    notifyListeners();
  }

  void setRecognizedTranscript(String text, {bool openReviewBar = true}) {
    _isListening = false;
    _isTranscribing = false;
    _audioLevel = 0.0;
    _recognizedText = text;
    _hasPendingTranscript = openReviewBar && text.trim().isNotEmpty;
    _voiceStatusBanner = text.trim().isEmpty
        ? 'No speech detected. Try speaking closer to your mic.'
        : null;
    notifyListeners();
  }

  void clearPendingTranscript() {
    _recognizedText = '';
    _hasPendingTranscript = false;
    _voiceStatusBanner = null;
    notifyListeners();
  }

  void setVoiceError(String message) {
    _isListening = false;
    _isTranscribing = false;
    _audioLevel = 0.0;
    _voiceStatusBanner = message;
    notifyListeners();
  }

  void setSpeaking(bool speaking) {
    _isSpeaking = speaking;
    notifyListeners();
  }

  void setDictateToCursor(bool value) {
    _dictateToCursor = value;
    _savePersistedSettings();
    notifyListeners();
  }

  void addMessage(ChatMessage msg) {
    final session = activeSession;
    if (msg.sender == 'user' &&
        (session.title == 'AIT Command Center' ||
            session.title.startsWith('New Chat'))) {
      final clean = msg.text.trim();
      session.title =
          clean.length > 32 ? '${clean.substring(0, 32)}...' : clean;
    }
    session.messages.add(msg);
    notifyListeners();
  }

  void updateSettings({
    String? apiKey,
    String? model,
    String? basePath,
    bool? confirmOverwrite,
    bool? voiceActivation,
    bool? wakeWordEnabled,
    bool? ttsEnabled,
    int? ttsRate,
    bool? autoLaunch,
    bool? startInFloatingMode,
    bool? minimizeToTrayOnClose,
    bool? firebaseProxy,
    AccentPreset? accentPreset,
    double? glassIntensity,
    double? orbSpeed,
  }) {
    if (apiKey != null) _claudeApiKey = apiKey;
    if (model != null) _claudeModel = model;
    if (basePath != null) _approvedBasePath = basePath;
    if (confirmOverwrite != null) {
      _requireConfirmationOnOverwrite = confirmOverwrite;
    }
    if (voiceActivation != null) _voiceActivationEnabled = voiceActivation;
    if (wakeWordEnabled != null) _wakeWordEnabled = wakeWordEnabled;
    if (ttsEnabled != null) _ttsEnabled = ttsEnabled;
    if (ttsRate != null) _ttsRate = ttsRate;
    if (autoLaunch != null) {
      _autoLaunchOnStartup = autoLaunch;
      desktopWindowService?.setAutoLaunch(autoLaunch);
    }
    if (startInFloatingMode != null) {
      _startInFloatingMode = startInFloatingMode;
    }
    if (minimizeToTrayOnClose != null) {
      _minimizeToTrayOnClose = minimizeToTrayOnClose;
    }
    if (firebaseProxy != null) _useFirebaseProxy = firebaseProxy;
    if (accentPreset != null) _accentPreset = accentPreset;
    if (glassIntensity != null) _glassIntensity = glassIntensity;
    if (orbSpeed != null) _orbSpeed = orbSpeed;

    _savePersistedSettings();
    notifyListeners();
  }

  void setPendingConfirmation(Map<String, dynamic>? confirmation) {
    _pendingConfirmation = confirmation;
    notifyListeners();
  }

  void _onExecutionEvent(ExecutionEvent event) {
    if (event.status == TaskStatus.awaitingConfirmation) {
      setPendingConfirmation(event.payload);
    } else if (event.status == TaskStatus.completed) {
      setPendingConfirmation(null);
      final task = taskStateNotifier.activeTask;
      String? actionPath;
      if (task != null) {
        for (final s in task.steps.reversed) {
          if (s.resultPath != null && s.resultPath!.isNotEmpty) {
            actionPath = s.resultPath;
            break;
          }
        }
      }
      addMessage(
        ChatMessage(
          id: 'msg-${DateTime.now().millisecondsSinceEpoch}',
          sender: 'ait',
          text: event.message.isNotEmpty
              ? event.message
              : 'Task completed successfully.',
          associatedTask: task,
          actionPath: actionPath,
        ),
      );
    } else if (event.status == TaskStatus.failed ||
        event.status == TaskStatus.cancelled) {
      setPendingConfirmation(null);
      addMessage(
        ChatMessage(
          id: 'msg-${DateTime.now().millisecondsSinceEpoch}',
          sender: 'ait',
          text:
              'Task ${event.status.name}: ${event.message}',
          associatedTask: taskStateNotifier.activeTask,
        ),
      );
    }
  }
}
