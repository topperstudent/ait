import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../../ux/app_state.dart';
import '../../ux/task_state.dart';
import '../../services/task_service.dart';

class TaskExecutionScreen extends StatelessWidget {
  final AppStateNotifier appState;
  final TaskStateNotifier taskState;
  final TaskService taskService;

  const TaskExecutionScreen({
    super.key,
    required this.appState,
    required this.taskState,
    required this.taskService,
  });

  @override
  Widget build(BuildContext context) {
    final activeTask = taskState.activeTask;
    final accent = AppTheme.accentFor(appState.accentPreset);
    final isRunning = taskState.isTaskRunning;

    return Scaffold(
      backgroundColor: AppTheme.darkCharcoal,
      body: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppTheme.darkMauve, AppTheme.darkCharcoal],
          ),
          border: Border.all(
            color: isRunning
                ? AppTheme.warningOrange.withValues(alpha: 0.7)
                : accent.withValues(alpha: 0.45),
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            // Draggable Floating Task Header
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => taskService.desktopWindowService.startDragging(),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: const BoxDecoration(
                  color: AppTheme.darkSurface,
                  border: Border(
                    bottom: BorderSide(color: AppTheme.darkMauveBorder),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.bolt_rounded, color: accent, size: 19),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'TASK EXECUTION',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 30, minHeight: 30),
                      onPressed: () =>
                          appState.setViewMode(AppViewMode.floatingAssistant),
                      icon: Icon(Icons.bubble_chart_rounded,
                          color: accent, size: 18),
                      tooltip: 'Floating Orb',
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 30, minHeight: 30),
                      onPressed: () =>
                          appState.setViewMode(AppViewMode.expandedChat),
                      icon: const Icon(Icons.open_in_full_rounded,
                          color: AppTheme.textPrimary, size: 17),
                      tooltip: 'Expand Chat',
                    ),
                  ],
                ),
              ),
            ),

            // Body
            Expanded(
              child: activeTask == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.task_alt_rounded,
                                size: 48, color: AppTheme.textMuted),
                            const SizedBox(height: 12),
                            const Text(
                              'No Active Task',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton(
                              onPressed: () => appState
                                  .setViewMode(AppViewMode.expandedChat),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: AppTheme.darkCharcoal,
                              ),
                              child: const Text('Back to Chat'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        // Current Task + Progress Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.darkSurfaceVariant,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      activeTask.status.name.toUpperCase(),
                                      style: TextStyle(
                                        color: accent,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${(activeTask.progress * 100).toInt()}%',
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                activeTask.userCommand,
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                taskState.statusMessage,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: activeTask.progress,
                                  minHeight: 7,
                                  backgroundColor: AppTheme.darkCharcoal,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    activeTask.status == TaskStatus.failed
                                        ? AppTheme.errorRed
                                        : accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),
                        const Text(
                          'EXECUTION STEPS',
                          style: TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 8),

                        ...List.generate(activeTask.steps.length, (i) {
                          final step = activeTask.steps[i];
                          final isCurrent = i == activeTask.currentStepIndex &&
                              step.isRunning;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: isCurrent
                                  ? AppTheme.darkMauveSurface
                                  : AppTheme.darkSurfaceVariant,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: step.isCompleted
                                    ? AppTheme.greenHighlight
                                        .withValues(alpha: 0.6)
                                    : (step.isFailed
                                        ? AppTheme.errorRed
                                        : (isCurrent
                                            ? accent
                                            : AppTheme.darkMauveBorder)),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (step.isCompleted)
                                  const Icon(Icons.check_circle_rounded,
                                      color: AppTheme.greenHighlight, size: 19)
                                else if (step.isFailed)
                                  const Icon(Icons.cancel_rounded,
                                      color: AppTheme.errorRed, size: 19)
                                else if (step.isRunning)
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor:
                                          AlwaysStoppedAnimation<Color>(accent),
                                    ),
                                  )
                                else
                                  const Icon(
                                      Icons.radio_button_unchecked_rounded,
                                      color: AppTheme.textMuted,
                                      size: 19),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        step.title,
                                        style: TextStyle(
                                          color: step.isCompleted || isCurrent
                                              ? AppTheme.textPrimary
                                              : AppTheme.textSecondary,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (step.resultMessage != null) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          step.resultMessage!,
                                          style: TextStyle(
                                            color: step.isFailed
                                                ? AppTheme.errorRed
                                                : accent,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ] else ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          step.description,
                                          style: const TextStyle(
                                            color: AppTheme.textMuted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),

                        if (taskState.activityLog.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          const Text(
                            'ACTIVITY LOG',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.darkSurface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.darkMauveBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: taskState.activityLog
                                  .take(6)
                                  .map(
                                    (entry) => Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Text(
                                        '• ${entry.message}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: entry.level == 'error'
                                              ? AppTheme.errorRed
                                              : (entry.level == 'success'
                                                  ? AppTheme.greenHighlight
                                                  : AppTheme.textSecondary),
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),

            // Bottom Action Bar
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: AppTheme.darkSurface,
                border: Border(
                  top: BorderSide(color: AppTheme.darkMauveBorder),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isRunning
                          ? () => taskService.cancelTask()
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.errorRed,
                        disabledBackgroundColor: AppTheme.darkSurfaceVariant,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.stop_rounded, size: 18),
                      label: const Text(
                        'Stop Task',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          appState.setViewMode(AppViewMode.expandedChat),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: accent),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: Icon(Icons.chat_rounded, color: accent, size: 17),
                      label: Text(
                        'Expand Chat',
                        style: TextStyle(color: accent, fontSize: 12.5),
                      ),
                    ),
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
