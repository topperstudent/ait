import 'dart:io';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../../ux/app_state.dart';
import '../../services/task_service.dart';

class SettingsScreen extends StatefulWidget {
  final AppStateNotifier appState;
  final TaskService? taskService;

  const SettingsScreen({
    super.key,
    required this.appState,
    this.taskService,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _apiKeyController;
  late TextEditingController _basePathController;
  late String _claudeModel;
  late bool _confirmOverwrite;
  late bool _voiceActivation;
  late bool _wakeWordEnabled;
  late bool _ttsEnabled;
  late int _ttsRate;
  late bool _autoLaunch;
  late bool _startInFloatingMode;
  late bool _minimizeToTrayOnClose;
  late bool _useFirebaseProxy;
  late bool _dictateToCursor;
  late AccentPreset _accentPreset;
  late double _glassIntensity;
  late double _orbSpeed;
  bool _obscureApiKey = true;

  @override
  void initState() {
    super.initState();
    final s = widget.appState;
    _apiKeyController = TextEditingController(text: s.claudeApiKey);
    _basePathController = TextEditingController(text: s.approvedBasePath);
    _claudeModel = s.claudeModel;
    _confirmOverwrite = s.requireConfirmationOnOverwrite;
    _voiceActivation = s.voiceActivationEnabled;
    _wakeWordEnabled = s.wakeWordEnabled;
    _ttsEnabled = s.ttsEnabled;
    _ttsRate = s.ttsRate;
    _autoLaunch = s.autoLaunchOnStartup;
    _startInFloatingMode = s.startInFloatingMode;
    _minimizeToTrayOnClose = s.minimizeToTrayOnClose;
    _useFirebaseProxy = s.useFirebaseProxy;
    _dictateToCursor = s.dictateToCursor;
    _accentPreset = s.accentPreset;
    _glassIntensity = s.glassIntensity;
    _orbSpeed = s.orbSpeed;
  }

  void _saveSettings() {
    widget.appState.updateSettings(
      apiKey: _apiKeyController.text.trim(),
      model: _claudeModel,
      basePath: _basePathController.text.trim(),
      confirmOverwrite: _confirmOverwrite,
      voiceActivation: _voiceActivation,
      wakeWordEnabled: _wakeWordEnabled,
      ttsEnabled: _ttsEnabled,
      ttsRate: _ttsRate,
      autoLaunch: _autoLaunch,
      startInFloatingMode: _startInFloatingMode,
      minimizeToTrayOnClose: _minimizeToTrayOnClose,
      firebaseProxy: _useFirebaseProxy,
      accentPreset: _accentPreset,
      glassIntensity: _glassIntensity,
      orbSpeed: _orbSpeed,
    );
    widget.appState.setDictateToCursor(_dictateToCursor);
    widget.taskService?.setWakeWordEnabled(_wakeWordEnabled);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Settings saved and applied.'),
        backgroundColor: AppTheme.greenHighlight,
      ),
    );
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _basePathController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(_accentPreset);
    final user = Platform.environment['USERPROFILE'] ?? 'C:\\Users';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.darkSurface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: accent),
          onPressed: () => widget.appState.setViewMode(AppViewMode.expandedChat),
        ),
        title: Row(
          children: [
            AitBrandMark(size: 28, glowColor: accent),
            const SizedBox(width: 10),
            const Text(
              'AIT Preferences & Configuration',
              style: TextStyle(color: AppTheme.textPrimary, fontSize: 16),
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              // 1. AI Configuration
              _sectionHeader('1. AI CONFIGURATION', Icons.psychology_rounded, accent),
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Anthropic Claude API Key',
                      style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _apiKeyController,
                      obscureText: _obscureApiKey,
                      style: TextStyle(color: accent, fontSize: 13),
                      decoration: InputDecoration(
                        hintText:
                            'sk-ant-api03-... (Optional: Local engine & PC control work offline)',
                        hintStyle: const TextStyle(color: AppTheme.textMuted),
                        filled: true,
                        fillColor: AppTheme.darkSurfaceVariant,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureApiKey
                                ? Icons.visibility_off
                                : Icons.visibility,
                            color: AppTheme.textMuted,
                          ),
                          onPressed: () =>
                              setState(() => _obscureApiKey = !_obscureApiKey),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Text(
                          'Claude Model',
                          style: TextStyle(
                              color: AppTheme.textPrimary, fontSize: 13),
                        ),
                        const Spacer(),
                        DropdownButton<String>(
                          value: _claudeModel,
                          dropdownColor: AppTheme.darkMauveSurface,
                          style: const TextStyle(
                              color: AppTheme.textPrimary, fontSize: 13),
                          items: const [
                            DropdownMenuItem(
                              value: 'claude-3-5-sonnet-20241022',
                              child: Text('Claude 3.5 Sonnet'),
                            ),
                            DropdownMenuItem(
                              value: 'claude-sonnet-4-20250514',
                              child: Text('Claude Sonnet 4'),
                            ),
                            DropdownMenuItem(
                              value: 'claude-3-5-haiku-20241022',
                              child: Text('Claude 3.5 Haiku (Fast)'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _claudeModel = v);
                          },
                        ),
                      ],
                    ),
                    const Divider(color: AppTheme.darkMauveBorder),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Route via Firebase Cloud Functions Proxy',
                        style: TextStyle(
                            color: AppTheme.textPrimary, fontSize: 13),
                      ),
                      subtitle: const Text(
                        'Keeps Anthropic API key stored server-side in Firebase secrets.',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                      ),
                      value: _useFirebaseProxy,
                      activeThumbColor: accent,
                      onChanged: (v) => setState(() => _useFirebaseProxy = v),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // 2. Voice Settings
              _sectionHeader(
                  '2. VOICE, WAKE WORD & WIN+H DICTATION', Icons.mic_rounded, accent),
              _card(
                Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        widget.appState.micAvailable
                            ? Icons.mic_rounded
                            : Icons.mic_off_rounded,
                        color: widget.appState.micAvailable
                            ? AppTheme.greenHighlight
                            : AppTheme.errorRed,
                      ),
                      title: Text(
                        'Microphone: ${widget.appState.micDeviceName}',
                        style: const TextStyle(
                            color: AppTheme.textPrimary, fontSize: 13),
                      ),
                      subtitle: Text(
                        widget.appState.micAvailable
                            ? 'Python Speech & Wake-Word engine active'
                            : 'Check Windows Microphone privacy permissions',
                        style: const TextStyle(
                            color: AppTheme.textMuted, fontSize: 11),
                      ),
                      trailing: OutlinedButton(
                        onPressed: () =>
                            widget.taskService?.toggleVoiceCapture(),
                        child: Text('Test Mic', style: TextStyle(color: accent)),
                      ),
                    ),
                    const Divider(color: AppTheme.darkMauveBorder),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Hands-Free Wake Word ("AIT" / "Hey AIT")',
                        style: TextStyle(
                            color: AppTheme.textPrimary, fontSize: 13),
                      ),
                      subtitle: const Text(
                        'Call "AIT" or "Hey AIT" anytime to wake the assistant and issue commands.',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                      ),
                      value: _wakeWordEnabled,
                      activeThumbColor: accent,
                      onChanged: (v) => setState(() => _wakeWordEnabled = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Push-to-Talk Shortcuts (Ctrl+Space / Global Ctrl+Shift+Space)',
                        style: TextStyle(
                            color: AppTheme.textPrimary, fontSize: 13),
                      ),
                      value: _voiceActivation,
                      activeThumbColor: accent,
                      onChanged: (v) => setState(() => _voiceActivation = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Win+H Mode: Type Recognized Speech into Active Window',
                        style: TextStyle(
                            color: AppTheme.textPrimary, fontSize: 13),
                      ),
                      subtitle: const Text(
                        'Automatically pastes spoken text wherever your cursor is focused.',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                      ),
                      value: _dictateToCursor,
                      activeThumbColor: accent,
                      onChanged: (v) => setState(() => _dictateToCursor = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Speak Concise Voice Responses (TTS)',
                        style: TextStyle(
                            color: AppTheme.textPrimary, fontSize: 13),
                      ),
                      value: _ttsEnabled,
                      activeThumbColor: accent,
                      onChanged: (v) => setState(() => _ttsEnabled = v),
                    ),
                    Row(
                      children: [
                        const Text(
                          'Speech Speed',
                          style: TextStyle(
                              color: AppTheme.textSecondary, fontSize: 12),
                        ),
                        Expanded(
                          child: Slider(
                            value: _ttsRate.toDouble(),
                            min: 130,
                            max: 240,
                            divisions: 11,
                            activeColor: accent,
                            onChanged: (v) =>
                                setState(() => _ttsRate = v.round()),
                          ),
                        ),
                        Text(
                          '$_ttsRate wpm',
                          style: TextStyle(color: accent, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // 3. Automation Permissions
              _sectionHeader(
                  '3. AUTOMATION PERMISSIONS', Icons.security_rounded, accent),
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Approved Workspace Directory',
                      style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _basePathController,
                      style: const TextStyle(
                          color: AppTheme.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppTheme.darkSurfaceVariant,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                        prefixIcon:
                            Icon(Icons.folder_open_rounded, color: accent),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('Desktop'),
                          onPressed: () => setState(
                              () => _basePathController.text = '$user\\Desktop'),
                        ),
                        ActionChip(
                          label: const Text('Documents'),
                          onPressed: () => setState(() =>
                              _basePathController.text = '$user\\Documents'),
                        ),
                        ActionChip(
                          label: const Text('Current Project'),
                          onPressed: () => setState(() =>
                              _basePathController.text = Directory.current.path),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Confirm Before Overwriting, Deleting, or Power Actions',
                        style: TextStyle(
                            color: AppTheme.textPrimary, fontSize: 13),
                      ),
                      value: _confirmOverwrite,
                      activeThumbColor: accent,
                      onChanged: (v) => setState(() => _confirmOverwrite = v),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // 4. Startup Preferences
              _sectionHeader(
                  '4. STARTUP & WINDOW PREFERENCES', Icons.desktop_windows_rounded, accent),
              _card(
                Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Launch AIT on Windows Startup',
                        style: TextStyle(
                            color: AppTheme.textPrimary, fontSize: 13),
                      ),
                      subtitle: const Text(
                        'Registers AIT in HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Run',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                      ),
                      value: _autoLaunch,
                      activeThumbColor: accent,
                      onChanged: (v) => setState(() => _autoLaunch = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Start in Compact Floating Assistant Mode',
                        style: TextStyle(
                            color: AppTheme.textPrimary, fontSize: 13),
                      ),
                      value: _startInFloatingMode,
                      activeThumbColor: accent,
                      onChanged: (v) =>
                          setState(() => _startInFloatingMode = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Minimize to System Tray on Close',
                        style: TextStyle(
                            color: AppTheme.textPrimary, fontSize: 13),
                      ),
                      value: _minimizeToTrayOnClose,
                      activeThumbColor: accent,
                      onChanged: (v) =>
                          setState(() => _minimizeToTrayOnClose = v),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // 5. Appearance Settings
              _sectionHeader(
                  '5. APPEARANCE SETTINGS', Icons.palette_rounded, accent),
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Accent Highlight Theme',
                      style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      children: [
                        ChoiceChip(
                          label: const Text('Emerald Cyan (AIT Default)'),
                          selected: _accentPreset == AccentPreset.emeraldCyan,
                          onSelected: (_) => setState(
                              () => _accentPreset = AccentPreset.emeraldCyan),
                        ),
                        ChoiceChip(
                          label: const Text('Mauve Violet'),
                          selected: _accentPreset == AccentPreset.mauveViolet,
                          onSelected: (_) => setState(
                              () => _accentPreset = AccentPreset.mauveViolet),
                        ),
                        ChoiceChip(
                          label: const Text('Warm Amber'),
                          selected: _accentPreset == AccentPreset.warmAmber,
                          onSelected: (_) => setState(
                              () => _accentPreset = AccentPreset.warmAmber),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Text(
                          'Orb Animation Speed',
                          style: TextStyle(
                              color: AppTheme.textSecondary, fontSize: 12),
                        ),
                        Expanded(
                          child: Slider(
                            value: _orbSpeed,
                            min: 0.5,
                            max: 2.0,
                            divisions: 6,
                            activeColor: accent,
                            onChanged: (v) => setState(() => _orbSpeed = v),
                          ),
                        ),
                        Text(
                          '${_orbSpeed.toStringAsFixed(1)}x',
                          style: TextStyle(color: accent, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 26),
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () {
                    _saveSettings();
                    widget.appState.setViewMode(AppViewMode.expandedChat);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: AppTheme.darkCharcoal,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.save_rounded),
                  label: const Text(
                    'Save & Apply Settings',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon, Color accent) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 17),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              color: accent,
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(Widget child) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.darkMauve,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.darkMauveBorder),
      ),
      child: child,
    );
  }
}
