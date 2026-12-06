import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../../ux/app_state.dart';
import '../../ux/task_state.dart';
import '../../services/task_service.dart';
import 'widgets/animated_orb.dart';

class FloatingAssistantScreen extends StatefulWidget {
  final AppStateNotifier appState;
  final TaskStateNotifier taskState;
  final TaskService taskService;

  const FloatingAssistantScreen({
    super.key,
    required this.appState,
    required this.taskState,
    required this.taskService,
  });

  @override
  State<FloatingAssistantScreen> createState() =>
      _FloatingAssistantScreenState();
}

class _FloatingAssistantScreenState extends State<FloatingAssistantScreen> {
  final TextEditingController _quickEditController = TextEditingController();
  String _lastTranscript = '';

  @override
  void dispose() {
    _quickEditController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeTask = widget.taskState.activeTask;
    final isExecuting = widget.taskState.isTaskRunning;
    final isListening = widget.appState.isListening;
    final isSpeaking = widget.appState.isSpeaking;
    final hasTranscript = widget.appState.hasPendingTranscript;
    final accent = AppTheme.accentFor(widget.appState.accentPreset);

    if (hasTranscript && widget.appState.recognizedText != _lastTranscript) {
      _lastTranscript = widget.appState.recognizedText;
      _quickEditController.text = _lastTranscript;
    }

    String statusText = 'Say "Hey AIT" or tap orb';
    if (isListening) {
      statusText = widget.appState.dictateToCursor
          ? 'Win+H Dictating...'
          : 'Listening... Speak now';
    } else if (widget.appState.isTranscribing) {
      statusText = 'Recognizing speech...';
    } else if (isSpeaking) {
      statusText = 'Speaking response...';
    } else if (isExecuting && activeTask != null) {
      final stepTitle = activeTask.steps.isNotEmpty
          ? activeTask
              .steps[activeTask.currentStepIndex
                  .clamp(0, activeTask.steps.length - 1)]
              .title
          : widget.taskState.statusMessage;
      statusText = stepTitle;
    } else if (widget.appState.voiceStatusBanner != null) {
      statusText = widget.appState.voiceStatusBanner!;
    }

    return Scaffold(
      backgroundColor: AppTheme.darkCharcoal,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.darkMauve,
              AppTheme.darkCharcoal,
            ],
          ),
          border: Border.all(
            color: isListening
                ? accent
                : (isExecuting
                    ? AppTheme.warningOrange
                    : accent.withValues(alpha: 0.45)),
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            // Draggable Frameless Title Bar
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) =>
                  widget.taskService.desktopWindowService.startDragging(),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.darkSurface.withValues(alpha: 0.7),
                  border: const Border(
                    bottom: BorderSide(color: AppTheme.darkMauveBorder),
                  ),
                ),
                child: Row(
                  children: [
                    AitBrandMark(size: 24, glowColor: accent),
                    const SizedBox(width: 8),
                    const Text(
                      'A I T',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2.0,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.appState.wakeWordEnabled
                            ? AppTheme.greenHighlight
                            : AppTheme.textMuted,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 28, minHeight: 28),
                      icon: Icon(
                        Icons.open_in_full_rounded,
                        color: accent,
                        size: 16,
                      ),
                      onPressed: () =>
                          widget.appState.setViewMode(AppViewMode.expandedChat),
                      tooltip: 'Expand Chat (Ctrl+M)',
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 28, minHeight: 28),
                      icon: const Icon(
                        Icons.remove_rounded,
                        color: AppTheme.textSecondary,
                        size: 18,
                      ),
                      onPressed: () => widget
                          .taskService.desktopWindowService
                          .minimizeWindow(),
                      tooltip: 'Minimize Window',
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 28, minHeight: 28),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppTheme.textSecondary,
                        size: 17,
                      ),
                      onPressed: () {
                        if (widget.appState.minimizeToTrayOnClose) {
                          widget.taskService.desktopWindowService.hideToTray();
                        } else {
                          widget.taskService.desktopWindowService.closeApp();
                        }
                      },
                      tooltip: widget.appState.minimizeToTrayOnClose
                          ? 'Hide to System Tray'
                          : 'Close AIT',
                    ),
                  ],
                ),
              ),
            ),

            // Orb + Draggable Center Area
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanStart: (_) =>
                    widget.taskService.desktopWindowService.startDragging(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: () => widget.taskService.toggleVoiceCapture(),
                        onDoubleTap: () => widget.appState
                            .setViewMode(AppViewMode.expandedChat),
                        child: AnimatedEnergyOrb(
                          size: 136,
                          isListening: isListening,
                          isExecuting: isExecuting,
                          isSpeaking: isSpeaking,
                          audioLevel: widget.appState.audioLevel,
                          speedMultiplier: widget.appState.orbSpeed,
                          accentColor: accent,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Status / Active Task Progress
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppTheme.darkSurfaceVariant
                              .withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.darkMauveBorder),
                        ),
                        child: Column(
                          children: [
                            Text(
                              statusText,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isExecuting
                                    ? AppTheme.warningOrange
                                    : accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (isExecuting && activeTask != null) ...[
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: activeTask.progress,
                                  minHeight: 4,
                                  backgroundColor: AppTheme.darkCharcoal,
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(accent),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      // Quick Edit & Run Recognized Speech inside Floating Window
                      if (hasTranscript) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.darkMauveSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: accent),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _quickEditController,
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 12,
                                  ),
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    border: InputBorder.none,
                                    hintText: 'Edit command...',
                                  ),
                                  onSubmitted: (val) {
                                    widget.appState.clearPendingTranscript();
                                    widget.taskService.executeCommand(val,
                                        fromVoice: true);
                                  },
                                ),
                              ),
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: Icon(Icons.play_arrow_rounded,
                                    color: accent, size: 22),
                                onPressed: () {
                                  final txt = _quickEditController.text.trim();
                                  widget.appState.clearPendingTranscript();
                                  if (txt.isNotEmpty) {
                                    widget.taskService
                                        .executeCommand(txt, fromVoice: true);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // Bottom Floating Action Deck
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              decoration: const BoxDecoration(
                color: AppTheme.darkSurface,
                border: Border(
                  top: BorderSide(color: AppTheme.darkMauveBorder),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Voice Push-to-Talk
                  Tooltip(
                    message: 'Voice Command (Ctrl+Shift+Space)',
                    child: InkWell(
                      onTap: () => widget.taskService.toggleVoiceCapture(),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: isListening ? AppTheme.errorRed : accent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isListening
                                  ? Icons.mic_off_rounded
                                  : Icons.mic_rounded,
                              color: isListening
                                  ? Colors.white
                                  : AppTheme.darkCharcoal,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isListening ? 'Stop' : 'Speak',
                              style: TextStyle(
                                color: isListening
                                    ? Colors.white
                                    : AppTheme.darkCharcoal,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Win+H Type Mode Toggle
                  IconButton(
                    onPressed: () => widget.appState
                        .setDictateToCursor(!widget.appState.dictateToCursor),
                    icon: Icon(
                      Icons.keyboard_voice_rounded,
                      color: widget.appState.dictateToCursor
                          ? accent
                          : AppTheme.textSecondary,
                      size: 20,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: widget.appState.dictateToCursor
                          ? accent.withValues(alpha: 0.18)
                          : AppTheme.darkSurfaceVariant,
                    ),
                    tooltip: 'Win+H Mode: Speak & Type into Active App',
                  ),

                  if (activeTask != null)
                    IconButton(
                      onPressed: () => widget.appState
                          .setViewMode(AppViewMode.taskExecution),
                      icon: Icon(Icons.checklist_rounded,
                          color: accent, size: 20),
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.darkSurfaceVariant,
                      ),
                      tooltip: 'Task Execution Progress',
                    ),

                  if (isExecuting)
                    IconButton(
                      onPressed: () => widget.taskService.cancelTask(),
                      icon: const Icon(Icons.stop_rounded,
                          color: Colors.white, size: 20),
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.errorRed,
                      ),
                      tooltip: 'Emergency Stop',
                    )
                  else
                    IconButton(
                      onPressed: () => widget.appState
                          .setViewMode(AppViewMode.expandedChat),
                      icon: const Icon(Icons.chat_bubble_outline_rounded,
                          color: AppTheme.textPrimary, size: 19),
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.darkSurfaceVariant,
                      ),
                      tooltip: 'Expand Chat',
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
