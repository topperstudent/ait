import 'dart:convert';
import 'dart:io';

class SettingsPersistenceService {
  static Directory _storageDir() {
    final appData = Platform.environment['APPDATA'] ??
        Platform.environment['TEMP'] ??
        Directory.systemTemp.path;
    final dir = Directory('$appData${Platform.pathSeparator}ait_desktopmode');
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  static File get _settingsFile =>
      File('${_storageDir().path}${Platform.pathSeparator}settings.json');

  static Map<String, dynamic> loadSettings() {
    try {
      if (_settingsFile.existsSync()) {
        final raw = _settingsFile.readAsStringSync();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
    } catch (_) {}
    return {};
  }

  static void saveSettings(Map<String, dynamic> data) {
    try {
      _settingsFile.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(data),
      );
    } catch (_) {}
  }
}
