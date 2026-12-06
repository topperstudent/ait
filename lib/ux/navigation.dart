import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_state.dart';

class KeyboardShortcutHandler extends StatelessWidget {
  final AppStateNotifier appState;
  final VoidCallback? onToggleVoice;
  final VoidCallback? onEmergencyStop;
  final Widget child;

  const KeyboardShortcutHandler({
    super.key,
    required this.appState,
    this.onToggleVoice,
    this.onEmergencyStop,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
          appState.clearMessages();
        },
        const SingleActivator(LogicalKeyboardKey.keyM, control: true): () {
          appState.toggleFloatingMode();
        },
        const SingleActivator(LogicalKeyboardKey.space, control: true): () {
          if (onToggleVoice != null) {
            onToggleVoice!();
          } else if (appState.isListening) {
            appState.stopVoiceListening();
          } else {
            appState.startVoiceListening();
          }
        },
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (appState.isListening) {
            appState.stopVoiceListening();
          } else if (appState.viewMode == AppViewMode.settings ||
              appState.viewMode == AppViewMode.taskExecution) {
            appState.setViewMode(AppViewMode.expandedChat);
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: child,
      ),
    );
  }
}
