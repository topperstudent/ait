import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../../ux/app_state.dart';
import '../../ux/task_state.dart';
import '../../services/task_service.dart';
import 'widgets/sidebar.dart';
import 'widgets/chat_bubble.dart';
import 'widgets/input_bar.dart';

class ExpandedChatScreen extends StatefulWidget {
  final AppStateNotifier appState;
  final TaskStateNotifier taskState;
  final TaskService taskService;

  const ExpandedChatScreen({
    super.key,
    required this.appState,
    required this.taskState,
    required this.taskService,
  });

  @override
  State<ExpandedChatScreen> createState() => _ExpandedChatScreenState();
}

class _ExpandedChatScreenState extends State<ExpandedChatScreen> {
  final ScrollController _scrollController = ScrollController();
  int _lastMsgCount = 0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottomIfNeeded() {
    final count = widget.appState.messages.length;
    if (count != _lastMsgCount) {
      _lastMsgCount = count;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    _scrollToBottomIfNeeded();
    final pending = widget.appState.pendingConfirmation;
    final accent = AppTheme.accentFor(widget.appState.accentPreset);
    final isRunning = widget.taskState.isTaskRunning;
    final status = widget.taskState.globalStatus;

    return Scaffold(
      body: Row(
        children: [
          SidebarWidget(
            appState: widget.appState,
            onNewChat: () => widget.appState.clearMessages(),
            onOpenSettings: () =>
                widget.appState.setViewMode(AppViewMode.settings),
            onSelectSession: (i) => widget.appState.selectSession(i),
            onDeleteSession: (i) => widget.appState.deleteSession(i),
            onSelectProject: (p) => widget.appState.setActiveProjectWorkspace(p),
          ),

          Expanded(
            child: Column(
              children: [
                // AI Profile & Controls Header
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: const BoxDecoration(
                    color: AppTheme.darkSurface,
                    border: Border(
                      bottom:
                          BorderSide(color: AppTheme.darkMauveBorder, width: 1),
                    ),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: constraints.maxWidth,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _StatusChip(
                                    status: status,
                                    isListening: widget.appState.isListening,
                                    isSpeaking: widget.appState.isSpeaking,
                                    accent: accent,
                                    message: widget.taskState.statusMessage,
                                  ),
                                  const SizedBox(width: 10),
                                  Tooltip(
                                    message:
                                        'Toggle hands-free "Hey AIT" wake word',
                                    child: InkWell(
                                      onTap: () => widget.taskService
                                          .setWakeWordEnabled(
                                        !widget.appState.wakeWordEnabled,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: widget.appState.wakeWordEnabled
                                              ? AppTheme.greenHighlight
                                                  .withValues(alpha: 0.14)
                                              : AppTheme.darkSurfaceVariant,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                            color:
                                                widget.appState.wakeWordEnabled
                                                    ? AppTheme.greenHighlight
                                                        .withValues(alpha: 0.5)
                                                    : AppTheme.darkMauveBorder,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              widget.appState.wakeWordEnabled
                                                  ? Icons.hearing_rounded
                                                  : Icons
                                                      .hearing_disabled_rounded,
                                              size: 14,
                                              color: widget
                                                      .appState.wakeWordEnabled
                                                  ? AppTheme.greenHighlight
                                                  : AppTheme.textMuted,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              widget.appState.wakeWordEnabled
                                                  ? '"Hey AIT" On'
                                                  : '"Hey AIT" Off',
                                              style: TextStyle(
                                                color: widget.appState
                                                        .wakeWordEnabled
                                                    ? AppTheme.greenHighlight
                                                    : AppTheme.textMuted,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 16),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (widget.taskState.activeTask != null) ...[
                                    TextButton.icon(
                                      onPressed: () => widget.appState
                                          .setViewMode(
                                              AppViewMode.taskExecution),
                                      icon: Icon(
                                        isRunning
                                            ? Icons.sync_rounded
                                            : Icons.analytics_outlined,
                                        color: accent,
                                        size: 17,
                                      ),
                                      label: Text(
                                        isRunning
                                            ? 'Live Task'
                                            : 'Task Monitor',
                                        style: TextStyle(
                                            color: accent, fontSize: 12),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  if (isRunning) ...[
                                    ElevatedButton.icon(
                                      onPressed: () =>
                                          widget.taskService.cancelTask(),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.errorRed,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                      ),
                                      icon: const Icon(Icons.stop_rounded,
                                          size: 16),
                                      label: const Text('Stop',
                                          style: TextStyle(fontSize: 12)),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  OutlinedButton.icon(
                                    onPressed: () => widget.appState
                                        .setViewMode(
                                            AppViewMode.floatingAssistant),
                                    style: OutlinedButton.styleFrom(
                                      side: BorderSide(
                                          color: accent.withValues(alpha: 0.7)),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 9),
                                    ),
                                    icon: Icon(
                                      Icons.picture_in_picture_alt_rounded,
                                      color: accent,
                                      size: 17,
                                    ),
                                    label: Text(
                                      'Float Mode',
                                      style: TextStyle(
                                          color: accent, fontSize: 12),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  IconButton(
                                    onPressed: () => widget.taskService
                                        .desktopWindowService
                                        .hideToTray(),
                                    icon: const Icon(
                                      Icons.minimize_rounded,
                                      color: AppTheme.textSecondary,
                                      size: 20,
                                    ),
                                    tooltip: 'Hide to System Tray',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Safety Confirmation Gate Banner
                if (pending != null)
                  Container(
                    width: double.infinity,
                    color: AppTheme.warningOrange.withValues(alpha: 0.14),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    child: Row(
                      children: [
                        const Icon(Icons.shield_rounded,
                            color: AppTheme.warningOrange),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'CONFIRMATION REQUIRED',
                                style: TextStyle(
                                  color: AppTheme.warningOrange,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              Text(
                                pending['reason']?.toString() ??
                                    'Action requires explicit confirmation before proceeding.',
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () => widget.taskService.confirmAndProceed(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.greenHighlight,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Approve'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => widget.taskService.cancelTask(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.errorRed,
                            side: const BorderSide(color: AppTheme.errorRed),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ],
                    ),
                  ),

                // Main Conversation Area
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0.0, -0.35),
                        radius: 1.15,
                        colors: [
                          AppTheme.darkMauve.withValues(alpha: 0.25),
                          AppTheme.darkCharcoal,
                        ],
                      ),
                    ),
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      itemCount: widget.appState.messages.length,
                      itemBuilder: (context, index) {
                        return ChatBubbleWidget(
                          message: widget.appState.messages[index],
                          accentColor: accent,
                          onOpenTaskMonitor: () => widget.appState
                              .setViewMode(AppViewMode.taskExecution),
                        );
                      },
                    ),
                  ),
                ),

                // Input Bar + Voice Review
                InputBarWidget(
                  appState: widget.appState,
                  onSendMessage: (text, {fromVoice = false}) =>
                      widget.taskService
                          .executeCommand(text, fromVoice: fromVoice),
                  onToggleVoice: () => widget.taskService.toggleVoiceCapture(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final TaskStatus status;
  final bool isListening;
  final bool isSpeaking;
  final Color accent;
  final String message;

  const _StatusChip({
    required this.status,
    required this.isListening,
    required this.isSpeaking,
    required this.accent,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    Color color = AppTheme.greenHighlight;
    String label = 'AIT READY';

    if (isListening) {
      color = accent;
      label = 'LISTENING';
    } else if (isSpeaking) {
      color = AppTheme.greenHighlight;
      label = 'SPEAKING';
    } else if (status == TaskStatus.thinking || status == TaskStatus.planning) {
      color = AppTheme.purpleGlow;
      label = status.name.toUpperCase();
    } else if (status == TaskStatus.executing) {
      color = AppTheme.warningOrange;
      label = 'EXECUTING';
    } else if (status == TaskStatus.awaitingConfirmation) {
      color = AppTheme.warningOrange;
      label = 'CONFIRMATION NEEDED';
    } else if (status == TaskStatus.failed) {
      color = AppTheme.errorRed;
      label = 'FAILED';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}
