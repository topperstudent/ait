import 'dart:io';

class ApplicationEngine {
  static final Map<String, String> _knownApps = {
    'notepad': 'notepad.exe',
    'calculator': 'calc.exe',
    'calc': 'calc.exe',
    'explorer': 'explorer.exe',
    'cmd': 'cmd.exe',
    'terminal': 'wt.exe',
    'powershell': 'powershell.exe',
    'vscode': 'code',
    'vs code': 'code',
    'android studio': 'studio64.exe',
    'androidstudio': 'studio64.exe',
    'chrome': 'chrome.exe',
    'edge': 'msedge.exe',
  };

  static Future<Map<String, dynamic>> openApplication(String appName, {String? targetPath}) async {
    try {
      final key = appName.trim().toLowerCase();
      final exe = _knownApps[key] ?? appName;

      ProcessResult result;
      if (targetPath != null && targetPath.isNotEmpty) {
        if (key.contains('code') || key.contains('vscode')) {
          result = await Process.run('cmd', ['/c', 'code', targetPath]);
        } else if (key.contains('studio')) {
          result = await Process.run('cmd', ['/c', 'start', 'studio64.exe', targetPath]);
        } else {
          result = await Process.run('cmd', ['/c', 'start', exe, targetPath]);
        }
      } else {
        result = await Process.run('cmd', ['/c', 'start', exe]);
      }

      if (result.exitCode == 0 || result.exitCode == 1) {
        return {
          'success': true,
          'message': 'Successfully launched application: $appName ${targetPath != null ? "($targetPath)" : ""}',
        };
      } else {
        return {
          'success': false,
          'message': 'Application launch command returned code ${result.exitCode}: ${result.stderr}',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to launch application "$appName": ${e.toString()}',
      };
    }
  }

  static Future<Map<String, dynamic>> openDevProject(String projectPath, {required String ide}) async {
    return openApplication(ide, targetPath: projectPath);
  }
}
