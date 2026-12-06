import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../../ux/app_state.dart';

class SidebarWidget extends StatelessWidget {
  final AppStateNotifier appState;
  final VoidCallback onNewChat;
  final VoidCallback onOpenSettings;
  final ValueChanged<int> onSelectSession;
  final ValueChanged<int> onDeleteSession;
  final ValueChanged<ProjectEntry> onSelectProject;

  const SidebarWidget({
    super.key,
    required this.appState,
    required this.onNewChat,
    required this.onOpenSettings,
    required this.onSelectSession,
    required this.onDeleteSession,
    required this.onSelectProject,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(appState.accentPreset);

    return Container(
      width: 268,
      decoration: const BoxDecoration(
        color: AppTheme.darkSurface,
        border: Border(
          right: BorderSide(color: AppTheme.darkMauveBorder, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Brand Header
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
            child: Row(
              children: [
                AitBrandMark(size: 42, glowColor: accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'A I T',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: appState.wakeWordEnabled
                                  ? AppTheme.greenHighlight
                                  : AppTheme.textMuted,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              appState.wakeWordEnabled
                                  ? 'Say "Hey AIT"'
                                  : 'Desktop Agent',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: accent.withValues(alpha: 0.9),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // New Chat Button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onNewChat,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        accent.withValues(alpha: 0.16),
                        AppTheme.greenHighlight.withValues(alpha: 0.12),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: accent.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_rounded, color: accent, size: 19),
                      const SizedBox(width: 8),
                      const Text(
                        'New Chat',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.darkCharcoal.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Ctrl+N',
                          style: TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              'CONVERSATIONS',
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Functional Chat History
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: appState.sessions.length,
              itemBuilder: (context, index) {
                final session = appState.sessions[index];
                final isSelected = index == appState.activeSessionIndex;
                return Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.darkMauveSurface.withValues(alpha: 0.72)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: isSelected
                        ? Border.all(color: accent.withValues(alpha: 0.35))
                        : null,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => onSelectSession(index),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 9),
                      child: Row(
                        children: [
                          Icon(
                            isSelected
                                ? Icons.chat_bubble_rounded
                                : Icons.chat_bubble_outline_rounded,
                            size: 15,
                            color: isSelected ? accent : AppTheme.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              session.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isSelected
                                    ? AppTheme.textPrimary
                                    : AppTheme.textSecondary,
                                fontSize: 12.5,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                          if (appState.sessions.length > 1)
                            InkWell(
                              onTap: () => onDeleteSession(index),
                              borderRadius: BorderRadius.circular(6),
                              child: const Padding(
                                padding: EdgeInsets.all(2),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Projects Section
          const Divider(color: AppTheme.darkMauveBorder, height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.folder_special_rounded,
                        size: 15, color: accent),
                    const SizedBox(width: 7),
                    const Text(
                      'WORKSPACE PROJECTS',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...appState.projects.map((proj) {
                  final active = appState.approvedBasePath.toLowerCase() ==
                      proj.path.toLowerCase();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: InkWell(
                      onTap: () => onSelectProject(proj),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: active
                              ? AppTheme.darkMauveSurface.withValues(alpha: 0.7)
                              : AppTheme.darkSurfaceVariant,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: active
                                ? accent.withValues(alpha: 0.55)
                                : AppTheme.darkMauveBorder,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              proj.kind == 'flutter'
                                  ? Icons.code_rounded
                                  : Icons.folder_outlined,
                              color: active ? accent : AppTheme.textSecondary,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                proj.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: active
                                      ? AppTheme.textPrimary
                                      : AppTheme.textSecondary,
                                  fontSize: 12,
                                  fontWeight: active
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                            ),
                            if (active)
                              const Icon(
                                Icons.check_circle_rounded,
                                color: AppTheme.greenHighlight,
                                size: 14,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),

          // Settings Footer
          const Divider(color: AppTheme.darkMauveBorder, height: 1),
          InkWell(
            onTap: onOpenSettings,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  Icon(Icons.tune_rounded, color: accent, size: 19),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Settings & Voice',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textMuted,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
