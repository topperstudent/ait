import 'package:flutter/material.dart';
import 'ui/theme/app_theme.dart';
import 'ux/app_state.dart';
import 'ux/task_state.dart';
import 'ux/navigation.dart';
import 'services/task_service.dart';
import 'services/python_companion_service.dart';
import 'services/desktop_window_service.dart';
import 'ui/chat/expanded_chat_screen.dart';
import 'ui/floating/floating_assistant_screen.dart';
import 'ui/execution/task_execution_screen.dart';
import 'ui/settings/settings_screen.dart';

class AitApp extends StatefulWidget {
  final bool enableNativeServices;

  const AitApp({
    super.key,
    this.enableNativeServices = true,
  });

  @override
  State<AitApp> createState() => _AitAppState();
}

class _AitAppState extends State<AitApp> {
  late TaskStateNotifier _taskStateNotifier;
  late AppStateNotifier _appStateNotifier;
  late PythonCompanionService _companionService;
  late DesktopWindowService _desktopWindowService;
  late TaskService _taskService;

  @override
  void initState() {
    super.initState();
    _taskStateNotifier = TaskStateNotifier();
    _desktopWindowService = DesktopWindowService();
    _companionService = PythonCompanionService();
    _appStateNotifier = AppStateNotifier(
      taskStateNotifier: _taskStateNotifier,
      desktopWindowService:
          widget.enableNativeServices ? _desktopWindowService : null,
    );
    _taskService = TaskService(
      appState: _appStateNotifier,
      taskState: _taskStateNotifier,
      companionService: _companionService,
      desktopWindowService: _desktopWindowService,
    );

    if (widget.enableNativeServices) {
      _taskService.initializeEngine();
      if (_appStateNotifier.viewMode == AppViewMode.floatingAssistant) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _desktopWindowService.setWindowMode('floating');
        });
      }
    }
  }

  @override
  void dispose() {
    _taskService.dispose();
    _companionService.dispose();
    _desktopWindowService.dispose();
    _taskStateNotifier.dispose();
    _appStateNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_appStateNotifier, _taskStateNotifier]),
      builder: (context, child) {
        return MaterialApp(
          title: 'AIT - Desktop Mode',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.buildTheme(_appStateNotifier.accentPreset),
          home: KeyboardShortcutHandler(
            appState: _appStateNotifier,
            onToggleVoice: () => _taskService.toggleVoiceCapture(),
            onEmergencyStop: () => _taskService.cancelTask(),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, animation) {
                return FadeTransition(opacity: animation, child: child);
              },
              child: _buildActiveScreen(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActiveScreen() {
    switch (_appStateNotifier.viewMode) {
      case AppViewMode.expandedChat:
        return ExpandedChatScreen(
          key: const ValueKey('expandedChat'),
          appState: _appStateNotifier,
          taskState: _taskStateNotifier,
          taskService: _taskService,
        );

      case AppViewMode.floatingAssistant:
        return FloatingAssistantScreen(
          key: const ValueKey('floatingAssistant'),
          appState: _appStateNotifier,
          taskState: _taskStateNotifier,
          taskService: _taskService,
        );

      case AppViewMode.taskExecution:
        return TaskExecutionScreen(
          key: const ValueKey('taskExecution'),
          appState: _appStateNotifier,
          taskState: _taskStateNotifier,
          taskService: _taskService,
        );

      case AppViewMode.settings:
        return SettingsScreen(
          key: const ValueKey('settings'),
          appState: _appStateNotifier,
          taskService: _taskService,
        );
    }
  }
}
