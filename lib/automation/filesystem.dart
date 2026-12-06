import 'dart:io';

class FileSystemEngine {
  static String get defaultDesktopPath {
    final userProfile =
        Platform.environment['USERPROFILE'] ?? 'C:\\Users\\Default';
    return '$userProfile\\Desktop';
  }

  static String resolvePath(String path, {String? basePath}) {
    final base = basePath ?? defaultDesktopPath;
    final clean = path.trim();
    if (clean.isEmpty || clean == '.') {
      return base;
    }
    if (clean.toLowerCase() == 'desktop') {
      return defaultDesktopPath;
    }
    if (clean.startsWith('C:\\') ||
        clean.startsWith('D:\\') ||
        clean.startsWith('/') ||
        clean.contains(':\\')) {
      return clean;
    }
    return '$base${Platform.pathSeparator}$clean';
  }

  static bool isPathAllowed(String fullPath, {required String basePath}) {
    final normTarget = File(fullPath).absolute.path.toLowerCase();
    final normBase = Directory(basePath).absolute.path.toLowerCase();
    final normDesktop = Directory(defaultDesktopPath).absolute.path.toLowerCase();
    return normTarget.startsWith(normBase) || normTarget.startsWith(normDesktop);
  }

  static Map<String, dynamic> createFolder(
    String rawPath, {
    String? basePath,
  }) {
    try {
      final fullPath = resolvePath(rawPath, basePath: basePath);
      final dir = Directory(fullPath);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
        return {
          'success': true,
          'message': 'Folder created at: $fullPath',
          'path': fullPath,
        };
      }
      return {
        'success': true,
        'message': 'Folder already exists at: $fullPath',
        'path': fullPath,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to create folder: $e',
      };
    }
  }

  static Map<String, dynamic> createFile(
    String rawPath,
    String content, {
    String? basePath,
    bool overwrite = false,
  }) {
    try {
      final fullPath = resolvePath(rawPath, basePath: basePath);
      final file = File(fullPath);

      if (file.existsSync() && !overwrite) {
        return {
          'success': false,
          'requiresConfirmation': true,
          'message': 'File already exists at $fullPath. Confirm overwrite?',
          'path': fullPath,
        };
      }

      file.parent.createSync(recursive: true);
      file.writeAsStringSync(content);
      return {
        'success': true,
        'message': 'File saved at: $fullPath (${content.length} chars)',
        'path': fullPath,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to create file: $e',
      };
    }
  }

  static Map<String, dynamic> listDirectory(
    String rawPath, {
    String? basePath,
  }) {
    try {
      final fullPath = resolvePath(rawPath, basePath: basePath);
      final dir = Directory(fullPath);

      if (!dir.existsSync()) {
        return {
          'success': false,
          'message': 'Directory does not exist: $fullPath',
        };
      }

      final entities = dir.listSync();
      final items = entities.map((e) {
        final isDir = e is Directory;
        final name = e.path.split(Platform.pathSeparator).last;
        return {
          'name': name,
          'path': e.path,
          'type': isDir ? 'directory' : 'file',
        };
      }).toList();

      final preview = items
          .take(12)
          .map((i) => '${i['type'] == 'directory' ? '[DIR]' : '[FILE]'} ${i['name']}')
          .join(', ');

      return {
        'success': true,
        'message':
            'Found ${items.length} items in $fullPath${items.isNotEmpty ? "\n$preview" : ""}',
        'items': items,
        'path': fullPath,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to list directory: $e',
      };
    }
  }

  static Map<String, dynamic> renameFile(
    String oldRawPath,
    String newRawPath, {
    String? basePath,
  }) {
    try {
      final oldFullPath = resolvePath(oldRawPath, basePath: basePath);
      final newFullPath = resolvePath(newRawPath, basePath: basePath);

      final file = File(oldFullPath);
      final dir = Directory(oldFullPath);

      if (file.existsSync()) {
        file.renameSync(newFullPath);
        return {
          'success': true,
          'message': 'Renamed file to $newFullPath',
          'path': newFullPath,
        };
      } else if (dir.existsSync()) {
        dir.renameSync(newFullPath);
        return {
          'success': true,
          'message': 'Renamed directory to $newFullPath',
          'path': newFullPath,
        };
      }
      return {
        'success': false,
        'message': 'Target does not exist: $oldFullPath',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to rename: $e',
      };
    }
  }

  static Map<String, dynamic> deleteItem(
    String rawPath, {
    required String basePath,
  }) {
    try {
      final fullPath = resolvePath(rawPath, basePath: basePath);
      if (!isPathAllowed(fullPath, basePath: basePath)) {
        return {
          'success': false,
          'message': 'Security block: $fullPath is outside approved workspace.',
        };
      }
      final file = File(fullPath);
      final dir = Directory(fullPath);
      if (file.existsSync()) {
        file.deleteSync();
        return {'success': true, 'message': 'Deleted file: $fullPath'};
      }
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
        return {'success': true, 'message': 'Deleted folder: $fullPath'};
      }
      return {'success': false, 'message': 'Item not found: $fullPath'};
    } catch (e) {
      return {'success': false, 'message': 'Delete failed: $e'};
    }
  }

  static Map<String, dynamic> organizeFolder(
    String rawPath, {
    String? basePath,
  }) {
    try {
      final fullPath = resolvePath(rawPath, basePath: basePath);
      final dir = Directory(fullPath);
      if (!dir.existsSync()) {
        return {'success': false, 'message': 'Directory not found: $fullPath'};
      }

      const categoryMap = {
        'Images': ['.png', '.jpg', '.jpeg', '.gif', '.webp', '.svg', '.ico'],
        'Documents': ['.pdf', '.doc', '.docx', '.txt', '.md', '.xlsx', '.csv', '.pptx'],
        'Code': ['.dart', '.py', '.js', '.ts', '.json', '.html', '.css', '.cpp', '.h'],
        'Archives': ['.zip', '.rar', '.7z', '.tar', '.gz'],
        'Media': ['.mp3', '.wav', '.mp4', '.mkv', '.mov'],
      };

      int movedCount = 0;
      for (final entity in dir.listSync()) {
        if (entity is! File) continue;
        final name = entity.path.split(Platform.pathSeparator).last;
        final dot = name.lastIndexOf('.');
        if (dot == -1) continue;
        final ext = name.substring(dot).toLowerCase();

        String? targetCat;
        for (final entry in categoryMap.entries) {
          if (entry.value.contains(ext)) {
            targetCat = entry.key;
            break;
          }
        }
        if (targetCat == null) continue;

        final catDir = Directory('$fullPath${Platform.pathSeparator}$targetCat');
        if (!catDir.existsSync()) catDir.createSync();
        final dest = '${catDir.path}${Platform.pathSeparator}$name';
        if (!File(dest).existsSync()) {
          entity.renameSync(dest);
          movedCount++;
        }
      }

      return {
        'success': true,
        'message': 'Organized $movedCount files into subfolders in $fullPath',
        'path': fullPath,
      };
    } catch (e) {
      return {'success': false, 'message': 'Organize failed: $e'};
    }
  }

  static Map<String, dynamic> searchFiles(
    String rawPath,
    String query, {
    String? basePath,
  }) {
    try {
      final fullPath = resolvePath(rawPath, basePath: basePath);
      final dir = Directory(fullPath);

      if (!dir.existsSync()) {
        return {
          'success': false,
          'message': 'Directory does not exist: $fullPath',
        };
      }

      final matches = <Map<String, String>>[];
      for (final entity in dir.listSync(recursive: true, followLinks: false)) {
        final name = entity.path.split(Platform.pathSeparator).last;
        if (name.toLowerCase().contains(query.toLowerCase())) {
          matches.add({
            'name': name,
            'path': entity.path,
            'type': entity is Directory ? 'directory' : 'file',
          });
        }
      }

      return {
        'success': true,
        'message': 'Search for "$query" found ${matches.length} matches.',
        'matches': matches,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to search files: $e',
      };
    }
  }
}
