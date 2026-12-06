import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../../ux/app_state.dart';

class InputBarWidget extends StatefulWidget {
  final AppStateNotifier appState;
  final void Function(String text, {bool fromVoice}) onSendMessage;
  final VoidCallback onToggleVoice;

  const InputBarWidget({
    super.key,
    required this.appState,
    required this.onSendMessage,
    required this.onToggleVoice,
  });

  @override
  State<InputBarWidget> createState() => _InputBarWidgetState();
}

class _InputBarWidgetState extends State<InputBarWidget> {
  final TextEditingController _controller = TextEditingController();
  final TextEditingController _transcriptController = TextEditingController();
  String _lastSyncedTranscript = '';

  final List<String> _quickChips = const [
    'Create a folder named Hackathon',
    'Check battery and CPU status',
    'Take a screenshot',
    'Open VS Code',
    'List desktop files',
    'Play Lofi beats on YouTube',
  ];

  void _handleSend() {
    final text = _controller.text.trim();
    if (text.isNotEmpty) {
      widget.onSendMessage(text, fromVoice: false);
      _controller.clear();
    }
  }

  void _executeTranscript() {
    final corrected = _transcriptController.text.trim();
    if (corrected.isNotEmpty) {
      widget.appState.clearPendingTranscript();
      widget.onSendMessage(corrected, fromVoice: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _transcriptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isListening = widget.appState.isListening;
    final isTranscribing = widget.appState.isTranscribing;
    final hasTranscript = widget.appState.hasPendingTranscript;
    final dictateMode = widget.appState.dictateToCursor;
    final accent = AppTheme.accentFor(widget.appState.accentPreset);

    if (hasTranscript &&
        widget.appState.recognizedText != _lastSyncedTranscript) {
      _lastSyncedTranscript = widget.appState.recognizedText;
      _transcriptController.text = _lastSyncedTranscript;
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: AppTheme.darkSurface,
        border: Border(
          top: BorderSide(color: AppTheme.darkMauveBorder, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Win+H Mode Pill + Quick Action Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 10),
                  child: FilterChip(
                    selected: dictateMode,
                    onSelected: (v) => widget.appState.setDictateToCursor(v),
                    backgroundColor: AppTheme.darkSurfaceVariant,
                    selectedColor: accent.withValues(alpha: 0.2),
                    checkmarkColor: accent,
                    side: BorderSide(
                      color: dictateMode ? accent : AppTheme.darkMauveBorder,
                    ),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                    avatar: Icon(
                      Icons.keyboard_voice_rounded,
                      size: 15,
                      color: dictateMode ? accent : AppTheme.textSecondary,
                    ),
                    label: Text(
                      dictateMode
                          ? 'Win+H Type Mode: ON'
                          : 'Win+H Type into Active App',
                      style: TextStyle(
                        color: dictateMode ? accent : AppTheme.textSecondary,
                        fontSize: 11.5,
                        fontWeight:
                            dictateMode ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
                ..._quickChips.map((chip) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8, bottom: 10),
                    child: ActionChip(
                      backgroundColor: AppTheme.darkSurfaceVariant,
                      side: const BorderSide(color: AppTheme.darkMauveBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      avatar: Icon(Icons.bolt_rounded, size: 14, color: accent),
                      label: Text(
                        chip,
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                      onPressed: () {
                        widget.onSendMessage(chip, fromVoice: false);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),

          // Live Listening / Audio Level / Voice Error Banner
          if (isListening ||
              isTranscribing ||
              widget.appState.voiceStatusBanner != null)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isListening ? accent : AppTheme.darkMauveBorder,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isListening
                        ? Icons.graphic_eq_rounded
                        : (isTranscribing
                            ? Icons.hourglass_top_rounded
                            : Icons.info_outline_rounded),
                    color: accent,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.appState.voiceStatusBanner ??
                              'Listening... Speak now',
                          style: TextStyle(
                            color: accent,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (isListening) ...[
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: widget.appState.audioLevel
                                  .clamp(0.08, 1.0),
                              minHeight: 4,
                              backgroundColor: AppTheme.darkCharcoal,
                              valueColor: AlwaysStoppedAnimation<Color>(accent),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (isListening)
                    TextButton(
                      onPressed: widget.onToggleVoice,
                      child: const Text(
                        'Stop',
                        style: TextStyle(color: AppTheme.errorRed),
                      ),
                    ),
                ],
              ),
            ),

          // Recognized Speech Correction Bar (before execution)
          if (hasTranscript)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.darkMauveSurface.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withValues(alpha: 0.6)),
              ),
              child: Row(
                children: [
                  Icon(Icons.record_voice_over_rounded,
                      color: accent, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _transcriptController,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 13,
                      ),
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'Recognized Speech (edit before running)',
                        labelStyle: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                        ),
                        border: InputBorder.none,
                      ),
                      onSubmitted: (_) => _executeTranscript(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _executeTranscript,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: AppTheme.darkCharcoal,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text(
                      'Run',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: () {
                      _lastSyncedTranscript = '';
                      widget.appState.clearPendingTranscript();
                    },
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppTheme.textSecondary,
                      size: 18,
                    ),
                    tooltip: 'Discard transcript',
                  ),
                ],
              ),
            ),

          // Main Input Row
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppTheme.darkMauve,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isListening ? accent : AppTheme.darkMauveBorder,
                    ),
                  ),
                  child: TextField(
                    controller: _controller,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 13.5,
                    ),
                    decoration: const InputDecoration(
                      hintText:
                          'Ask AIT or command your PC (e.g., "Create folder Hackathon", "Volume up", "Open Chrome")...',
                      hintStyle: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12.5,
                      ),
                      border: InputBorder.none,
                    ),
                    onSubmitted: (_) => _handleSend(),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Mic Push-to-Talk Button
              Tooltip(
                message: 'Voice Command (Ctrl+Space or global Ctrl+Shift+Space)',
                child: InkWell(
                  onTap: widget.onToggleVoice,
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: isListening
                          ? AppTheme.errorRed.withValues(alpha: 0.22)
                          : AppTheme.darkSurfaceVariant,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isListening
                            ? AppTheme.errorRed
                            : accent.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Icon(
                      isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                      color: isListening ? AppTheme.errorRed : accent,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Send Button
              Tooltip(
                message: 'Send Command',
                child: InkWell(
                  onTap: _handleSend,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.35),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.arrow_upward_rounded,
                      color: AppTheme.darkCharcoal,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
