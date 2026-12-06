import 'dart:async';
import 'filesystem.dart';
import 'applications.dart';
import 'browser.dart';
import '../ux/task_state.dart';
import '../services/python_companion_service.dart';
import '../services/desktop_window_service.dart';

class WindowsBridgeEngine {
  bool _isCancelled = false;
  final PythonCompanionService? companion;
  final DesktopWindowService? windowService;

  WindowsBridgeEngine({
    this.companion,
    this.windowService,
  });

  void cancelCurrentExecution() {
    _isCancelled = true;
  }

  void resetCancellation() {
    _isCancelled = false;
  }

  Future<Map<String, dynamic>> executeStep({
    required TaskStep step,
    required String approvedBasePath,
    required bool requireConfirmationOnOverwrite,
  }) async {
    if (_isCancelled) {
      return {
        'success': false,
        'cancelled': true,
        'message': 'Execution cancelled by user.',
      };
    }

    final tool = step.toolName.toLowerCase().trim();
    final args = step.arguments;

    try {
      switch (tool) {
        case 'create_folder':
        case 'createfolder':
          final path =
              args['path'] ?? args['folder_name'] ?? args['name'] ?? 'NewFolder';
          return FileSystemEngine.createFolder(
            path.toString(),
            basePath: approvedBasePath,
          );

        case 'create_file':
        case 'createfile':
          final path = args['path'] ?? args['file_name'] ?? 'file.txt';
          final content = args['content'] ?? args['text'] ?? '';
          final overwrite =
              args['overwrite'] == true || !requireConfirmationOnOverwrite;
          return FileSystemEngine.createFile(
            path.toString(),
            content.toString(),
            basePath: approvedBasePath,
            overwrite: overwrite,
          );

        case 'list_directory':
        case 'listdirectory':
          final path = args['path'] ?? args['directory'] ?? '.';
          return FileSystemEngine.listDirectory(
            path.toString(),
            basePath: approvedBasePath,
          );

        case 'rename_file':
        case 'renamefile':
          final oldPath = args['old_path'] ?? args['old_name'] ?? '';
          final newPath = args['new_path'] ?? args['new_name'] ?? '';
          return FileSystemEngine.renameFile(
            oldPath.toString(),
            newPath.toString(),
            basePath: approvedBasePath,
          );

        case 'organize_folder':
          final path = args['path'] ?? '.';
          return FileSystemEngine.organizeFolder(
            path.toString(),
            basePath: approvedBasePath,
          );

        case 'delete_item':
          final path = args['path'] ?? '';
          return FileSystemEngine.deleteItem(
            path.toString(),
            basePath: approvedBasePath,
          );

        case 'search_files':
        case 'searchfiles':
          final query = args['query'] ?? '';
          final targetDir = args['target_dir'] ?? '.';
          return FileSystemEngine.searchFiles(
            targetDir.toString(),
            query.toString(),
            basePath: approvedBasePath,
          );

        case 'open_application':
        case 'openapplication':
          final appName = args['app_name'] ?? args['name'] ?? 'notepad';
          final targetPath = args['target_path'] ?? args['path'];
          if (companion != null && companion!.isRunning) {
            return await companion!.runPcAction('launch_app', {
              'app_name': appName.toString(),
              if (targetPath != null) 'target_path': targetPath.toString(),
            });
          }
          return await ApplicationEngine.openApplication(
            appName.toString(),
            targetPath: targetPath?.toString(),
          );

        case 'open_website':
        case 'openwebsite':
          final url = args['url'] ?? 'https://google.com';
          return await BrowserEngine.openWebsite(url.toString());

        case 'search_web':
        case 'searchweb':
          final query = args['query'] ?? 'Flutter desktop';
          return await BrowserEngine.searchWeb(query.toString());

        case 'search_youtube':
        case 'searchyoutube':
          final query = args['query'] ?? 'Lofi hip hop beats';
          return await BrowserEngine.searchYouTube(query.toString());

        case 'media_control':
          final action = args['action']?.toString() ?? 'play_pause';
          if (windowService != null) {
            await windowService!.sendMediaKey(action);
            return {'success': true, 'message': 'Media action sent: $action'};
          }
          return {'success': false, 'message': 'Window bridge unavailable.'};

        case 'type_text':
          return await _requireCompanion(
            'type_text',
            {
              'text': args['text']?.toString() ?? '',
              'press_enter': args['press_enter'] == true,
            },
          );

        case 'press_hotkey':
          return await _requireCompanion(
            'press_hotkey',
            {'keys': args['keys'] ?? []},
          );

        case 'system_volume':
          return await _requireCompanion(
            'system_volume',
            {
              'volume_action': args['volume_action']?.toString() ?? 'mute',
              'steps': args['steps'] ?? 5,
            },
          );

        case 'set_brightness':
          return await _requireCompanion(
            'set_brightness',
            {'level': args['level'] ?? 70},
          );

        case 'take_screenshot':
          return await _requireCompanion(
            'take_screenshot',
            {'save_dir': approvedBasePath},
          );

        case 'window_control':
          return await _requireCompanion(
            'window_control',
            {
              'window_action': args['window_action']?.toString() ?? 'list',
              'title': args['title']?.toString() ?? '',
            },
          );

        case 'system_status':
          return await _requireCompanion('system_status', {});

        case 'power_action':
          return await _requireCompanion(
            'power_action',
            {'power_action': args['power_action']?.toString() ?? 'lock'},
          );

        case 'create_flutter_project':
          final projectName =
              args['project_name']?.toString() ?? 'ait_generated_app';
          final folderResult = FileSystemEngine.createFolder(
            projectName,
            basePath: approvedBasePath,
          );
          if (folderResult['success'] != true) return folderResult;
          FileSystemEngine.createFile(
            '$projectName\\lib\\main.dart',
            "import 'package:flutter/material.dart';\n\nvoid main() => runApp(const MaterialApp(home: Scaffold(body: Center(child: Text('$projectName created by AIT')))));\n",
            basePath: approvedBasePath,
            overwrite: true,
          );
          return {
            'success': true,
            'message':
                'Flutter project "$projectName" created at ${folderResult['path']}',
            'path': folderResult['path'],
          };

        default:
          return {
            'success': false,
            'message': 'Unknown automation tool: $tool',
          };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Automation error: $e',
      };
    }
  }

  Future<Map<String, dynamic>> _requireCompanion(
    String action,
    Map<String, dynamic> args,
  ) async {
    if (companion == null) {
      return {
        'success': false,
        'message': 'Python companion service not attached.',
      };
    }
    return await companion!.runPcAction(action, args);
  }
}
