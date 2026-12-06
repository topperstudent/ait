import 'dart:io';
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../../ux/app_state.dart';
import '../../../ux/task_state.dart';

class ChatBubbleWidget extends StatelessWidget {
  final ChatMessage message;
  final Color accentColor;
  final VoidCallback? onOpenTaskMonitor;

  const ChatBubbleWidget({
    super.key,
    required this.message,
    this.accentColor = AppTheme.cyanAccent,
    this.onOpenTaskMonitor,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.sender == 'user';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7.0, horizontal: 16.0),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            AitBrandMark(size: 34, glowColor: accentColor),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 13),
                decoration: BoxDecoration(
                  color: isUser
                      ? AppTheme.warmCream
                      : AppTheme.darkMauve.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isUser ? 18 : 4),
                    bottomRight: Radius.circular(isUser ? 4 : 18),
                  ),
                  border: isUser
                      ? Border.all(color: AppTheme.warmCreamDark, width: 1)
                      : Border.all(
                          color: accentColor.withValues(alpha: 0.25),
                          width: 1,
                        ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isUser && message.isVoiceMessage)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.mic_rounded,
                              size: 12,
                              color: AppTheme.emeraldDeep,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Voice Command',
                              style: TextStyle(
                                color: AppTheme.warmCreamText
                                    .withValues(alpha: 0.65),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    _FormattedMessageText(
                      text: message.text,
                      baseColor: isUser
                          ? AppTheme.warmCreamText
                          : AppTheme.textPrimary,
                      codeBg: isUser
                          ? AppTheme.warmCreamDark
                          : AppTheme.darkSurfaceVariant,
                      accentColor:
                          isUser ? AppTheme.emeraldDeep : accentColor,
                    ),
                    if (message.associatedTask != null) ...[
                      const SizedBox(height: 10),
                      _TaskSummaryChip(
                        task: message.associatedTask!,
                        accentColor: accentColor,
                        actionPath: message.actionPath,
                        onOpenTaskMonitor: onOpenTaskMonitor,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 10),
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.warmCream.withValues(alpha: 0.14),
                border: Border.all(
                  color: AppTheme.warmCream.withValues(alpha: 0.3),
                ),
              ),
              child: const Icon(
                Icons.person_rounded,
                color: AppTheme.warmCream,
                size: 18,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TaskSummaryChip extends StatelessWidget {
  final TaskModel task;
  final Color accentColor;
  final String? actionPath;
  final VoidCallback? onOpenTaskMonitor;

  const _TaskSummaryChip({
    required this.task,
    required this.accentColor,
    this.actionPath,
    this.onOpenTaskMonitor,
  });

  @override
  Widget build(BuildContext context) {
    final isOk = task.status == TaskStatus.completed;
    final statusColor = isOk
        ? AppTheme.greenHighlight
        : (task.status == TaskStatus.failed
            ? AppTheme.errorRed
            : AppTheme.warningOrange);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.darkSurfaceVariant,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: statusColor.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(
            isOk ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            color: statusColor,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${task.completedStepCount}/${task.totalStepCount} steps • ${task.status.name.toUpperCase()}',
              style: TextStyle(
                color: statusColor,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (actionPath != null && actionPath!.isNotEmpty)
            TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () {
                Process.run('explorer.exe', ['/select,', actionPath!]);
              },
              icon: Icon(Icons.folder_open_rounded,
                  size: 14, color: accentColor),
              label: Text(
                'Reveal',
                style: TextStyle(color: accentColor, fontSize: 11),
              ),
            ),
          if (onOpenTaskMonitor != null)
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: onOpenTaskMonitor,
              child: Text(
                'Details',
                style: TextStyle(color: accentColor, fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }
}

class _FormattedMessageText extends StatelessWidget {
  final String text;
  final Color baseColor;
  final Color codeBg;
  final Color accentColor;

  const _FormattedMessageText({
    required this.text,
    required this.baseColor,
    required this.codeBg,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`)');
    int index = 0;

    for (final match in pattern.allMatches(text)) {
      if (match.start > index) {
        spans.add(TextSpan(text: text.substring(index, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        );
      } else if (token.startsWith('`')) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: codeBg,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                token.substring(1, token.length - 1),
                style: TextStyle(
                  color: accentColor,
                  fontFamily: 'Consolas',
                  fontSize: 12.5,
                ),
              ),
            ),
          ),
        );
      }
      index = match.end;
    }

    if (index < text.length) {
      spans.add(TextSpan(text: text.substring(index)));
    }

    return SelectableText.rich(
      TextSpan(
        style: TextStyle(
          color: baseColor,
          fontSize: 13.5,
          height: 1.48,
        ),
        children: spans,
      ),
    );
  }
}
