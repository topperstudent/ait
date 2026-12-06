import '../ux/task_state.dart';

class ExecutionPlan {
  final String id;
  final String userCommand;
  final List<TaskStep> steps;
  final bool requiresUserConfirmation;
  final String? confirmationReason;
  final bool isConversationalOnly;
  final String? conversationalReply;

  ExecutionPlan({
    required this.id,
    required this.userCommand,
    required this.steps,
    this.requiresUserConfirmation = false,
    this.confirmationReason,
    this.isConversationalOnly = false,
    this.conversationalReply,
  });
}

class PlannerEngine {
  static int _idCounter = 1000;

  static String _generateId() {
    _idCounter++;
    return 'step-${DateTime.now().millisecondsSinceEpoch}-$_idCounter';
  }

  static String stripWakeWord(String input) {
    var text = input.trim();
    final wakePattern = RegExp(
      r'^(hey|hi|ok|okay|hello|yo)?\s*(ait|a\.i\.t\.?|eight|ate)\b[\s,.:;-]*',
      caseSensitive: false,
    );
    text = text.replaceFirst(wakePattern, '').trim();
    return text;
  }

  static ExecutionPlan parsePlanFromLocalIntent(String rawCommand) {
    final original = rawCommand.trim();
    final cmd = stripWakeWord(original);
    final lower = cmd.toLowerCase();

    // 1. Direct wake-word or greeting / conversational query
    if (cmd.isEmpty ||
        RegExp(r'^(hi|hello|hey|yo|sup|good morning|good evening|good afternoon|how are you|who are you|what are you|thanks|thank you)\b')
            .hasMatch(lower)) {
      return ExecutionPlan(
        id: 'chat-${DateTime.now().millisecondsSinceEpoch}',
        userCommand: original,
        steps: const [],
        isConversationalOnly: true,
        conversationalReply: cmd.isEmpty
            ? "Yes, I'm here! Tell me what you'd like to do on your PC, or ask me to type, open apps, manage files, or check system status."
            : "Hello! I'm **AIT**, ready to control your Windows PC. Try saying:\n• \"Create a folder named Hackathon\"\n• \"Take a screenshot\"\n• \"Check battery and CPU status\"\n• \"Open VS Code\" or \"Play Lofi beats on YouTube\"\n• \"Type Hello world\" (Win+H style dictation)",
      );
    }

    if (lower == 'help' ||
        lower.contains('what can you do') ||
        lower.contains('your capabilities') ||
        lower.contains('commands')) {
      return ExecutionPlan(
        id: 'chat-${DateTime.now().millisecondsSinceEpoch}',
        userCommand: original,
        steps: const [],
        isConversationalOnly: true,
        conversationalReply:
            "Here is what I can automate locally on your Windows PC:\n"
            "• **Voice & Win+H Dictation**: Say \"AIT\" / \"Hey AIT\" anytime, or press `Ctrl+Shift+Space` globally to dictate into any app.\n"
            "• **Files & Projects**: Create folders/files, list directories, rename, search, organize desktop files, create Flutter projects.\n"
            "• **Apps & Windows**: Open VS Code, Android Studio, Chrome, Terminal, Spotify, or focus/minimize/maximize any open window.\n"
            "• **PC & Laptop Controls**: Volume up/down/mute, screen brightness, take screenshots, battery/CPU/RAM status, media playback, lock screen.\n"
            "• **Web & Media**: Open URLs, Google search, YouTube search.",
      );
    }

    // Split multi-step commands like "create folder Hackathon and open vscode"
    final segments = _splitCompoundCommand(cmd);
    final steps = <TaskStep>[];
    bool requiresConfirmation = false;
    String? confirmationReason;

    for (final seg in segments) {
      final parsed = _parseSingleSegment(seg, original);
      steps.addAll(parsed.steps);
      if (parsed.requiresConfirmation) {
        requiresConfirmation = true;
        confirmationReason ??= parsed.reason;
      }
    }

    if (steps.isEmpty) {
      return ExecutionPlan(
        id: 'chat-${DateTime.now().millisecondsSinceEpoch}',
        userCommand: original,
        steps: const [],
        isConversationalOnly: true,
        conversationalReply:
            'I heard "$cmd", which sounds conversational rather than a local PC command.\n'
            'To run custom AI reasoning for open-ended questions, add your **Claude API key** in Settings, or give a direct action like `"Open Chrome"`, `"Volume up"`, `"Take a screenshot"`, or `"Create folder Projects"`.',
      );
    }

    return ExecutionPlan(
      id: 'plan-${DateTime.now().millisecondsSinceEpoch}',
      userCommand: original,
      steps: steps,
      requiresUserConfirmation: requiresConfirmation,
      confirmationReason: confirmationReason,
    );
  }

  static List<String> _splitCompoundCommand(String cmd) {
    final parts = cmd.split(RegExp(r'\s+(?:and then|then|and)\s+', caseSensitive: false));
    if (parts.length <= 1) return [cmd];
    // Keep parts that look like actionable clauses; otherwise keep whole command.
    final actionable = parts.where((p) => p.trim().length > 2).toList();
    return actionable.isEmpty ? [cmd] : actionable;
  }

  static ({List<TaskStep> steps, bool requiresConfirmation, String? reason})
      _parseSingleSegment(String seg, String originalCommand) {
    final cmd = seg.trim();
    final lower = cmd.toLowerCase();
    final steps = <TaskStep>[];
    bool requiresConfirmation = false;
    String? reason;

    // A. Win+H style Type / Dictate into active window
    if (lower.startsWith('type ') ||
        lower.startsWith('dictate ') ||
        lower.contains('type into active window')) {
      final textToType = _extractQuery(cmd, ['type into active window', 'dictate', 'type']);
      if (textToType.isNotEmpty) {
        steps.add(
          TaskStep(
            id: _generateId(),
            title: 'Dictate Text into Active Window',
            description: 'Typing "$textToType" at cursor.',
            toolName: 'type_text',
            arguments: {'text': textToType, 'press_enter': false},
          ),
        );
        return (steps: steps, requiresConfirmation: false, reason: null);
      }
    }

    // B. Screenshot
    if (lower.contains('screenshot') || lower.contains('capture screen')) {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Capture Desktop Screenshot',
          description: 'Saving screenshot to workspace.',
          toolName: 'take_screenshot',
          arguments: {},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }

    // C. System Status (CPU, RAM, Battery)
    if (lower.contains('battery') ||
        lower.contains('system status') ||
        lower.contains('cpu') ||
        lower.contains('ram') ||
        lower.contains('memory')) {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Read PC & Laptop Status',
          description: 'Checking CPU, RAM, battery, and active window.',
          toolName: 'system_status',
          arguments: {},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }

    // D. Volume control
    if (lower.contains('volume') || lower == 'mute' || lower == 'unmute') {
      String action = 'mute';
      if (lower.contains('up') || lower.contains('increase') || lower.contains('louder')) {
        action = 'up';
      } else if (lower.contains('down') || lower.contains('decrease') || lower.contains('quieter') || lower.contains('lower')) {
        action = 'down';
      }
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Adjust Volume ($action)',
          description: 'Sending Windows audio command.',
          toolName: 'system_volume',
          arguments: {'volume_action': action, 'steps': 5},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }

    // E. Brightness control
    if (lower.contains('brightness')) {
      final match = RegExp(r'(\d{1,3})').firstMatch(lower);
      int level = 70;
      if (match != null) {
        level = int.tryParse(match.group(1) ?? '70') ?? 70;
      } else if (lower.contains('low') || lower.contains('dim')) {
        level = 30;
      } else if (lower.contains('max') || lower.contains('full') || lower.contains('high')) {
        level = 100;
      }
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Set Screen Brightness ($level%)',
          description: 'Updating laptop display brightness.',
          toolName: 'set_brightness',
          arguments: {'level': level.clamp(10, 100)},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }

    // F. Power actions (Safety gated!)
    if (lower.contains('lock pc') ||
        lower.contains('lock screen') ||
        lower.contains('lock computer') ||
        lower == 'lock') {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Lock Windows Workstation',
          description: 'Locks the current Windows session.',
          toolName: 'power_action',
          arguments: {'power_action': 'lock'},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }
    if (lower.contains('shutdown') || lower.contains('shut down')) {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Shutdown PC',
          description: 'Shuts down the computer.',
          toolName: 'power_action',
          arguments: {'power_action': 'shutdown'},
        ),
      );
      return (
        steps: steps,
        requiresConfirmation: true,
        reason: 'Confirm PC shutdown before proceeding.',
      );
    }
    if (lower.contains('restart pc') || lower.contains('reboot')) {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Restart PC',
          description: 'Restarts the computer.',
          toolName: 'power_action',
          arguments: {'power_action': 'restart'},
        ),
      );
      return (
        steps: steps,
        requiresConfirmation: true,
        reason: 'Confirm PC restart before proceeding.',
      );
    }
    if (lower.contains('sleep pc') || lower.contains('go to sleep')) {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Put PC to Sleep',
          description: 'Suspends the computer.',
          toolName: 'power_action',
          arguments: {'power_action': 'sleep'},
        ),
      );
      return (
        steps: steps,
        requiresConfirmation: true,
        reason: 'Confirm putting your PC to sleep.',
      );
    }

    // G. Window management
    if (lower.contains('show desktop') || lower.contains('minimize all')) {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Show Desktop',
          description: 'Minimizing all open windows.',
          toolName: 'window_control',
          arguments: {'window_action': 'show_desktop'},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }
    if (lower.contains('list windows') || lower.contains('open windows')) {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'List Open Windows',
          description: 'Enumerating running desktop windows.',
          toolName: 'window_control',
          arguments: {'window_action': 'list'},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }
    for (final wAct in ['minimize ', 'maximize ', 'focus ', 'switch to ', 'close ']) {
      if (lower.startsWith(wAct) && !lower.contains('file') && !lower.contains('folder')) {
        final target = cmd.substring(wAct.length).trim();
        final mapped = wAct.startsWith('switch') ? 'focus' : wAct.trim();
        steps.add(
          TaskStep(
            id: _generateId(),
            title: '${mapped[0].toUpperCase()}${mapped.substring(1)} Window: $target',
            description: 'Controlling "$target" window.',
            toolName: 'window_control',
            arguments: {'window_action': mapped, 'title': target},
          ),
        );
        if (mapped == 'close') {
          requiresConfirmation = true;
          reason = 'Closing "$target" may discard unsaved work.';
        }
        return (steps: steps, requiresConfirmation: requiresConfirmation, reason: reason);
      }
    }

    // H. Media control
    if (lower == 'pause' ||
        lower == 'play' ||
        lower.contains('pause music') ||
        lower.contains('resume music') ||
        lower.contains('play pause')) {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Toggle Media Play/Pause',
          description: 'Sending system media play/pause key.',
          toolName: 'media_control',
          arguments: {'action': 'play_pause'},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }
    if (lower.contains('next song') || lower.contains('next track') || lower == 'next') {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Next Media Track',
          description: 'Skipping to next track.',
          toolName: 'media_control',
          arguments: {'action': 'next'},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }
    if (lower.contains('previous song') || lower.contains('previous track')) {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Previous Media Track',
          description: 'Returning to previous track.',
          toolName: 'media_control',
          arguments: {'action': 'previous'},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }

    // I. Delete item (Always requires confirmation!)
    if (lower.startsWith('delete ') || lower.contains('delete file') || lower.contains('delete folder')) {
      final target = _extractNameAfterKeywords(cmd, ['delete file', 'delete folder', 'delete']);
      if (target.isNotEmpty) {
        steps.add(
          TaskStep(
            id: _generateId(),
            title: 'Delete: $target',
            description: 'Removing "$target" from approved workspace.',
            toolName: 'delete_item',
            arguments: {'path': target},
          ),
        );
        return (
          steps: steps,
          requiresConfirmation: true,
          reason: 'Deleting "$target" cannot be undone. Confirm deletion?',
        );
      }
    }

    // J. Flutter project creation
    if (lower.contains('flutter project')) {
      final name = _extractNameAfterKeywords(cmd, ['flutter project named', 'flutter project called', 'flutter project']);
      final clean = name.isNotEmpty ? name : 'ait_flutter_app';
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Create Flutter Project: $clean',
          description: 'Generating boilerplate Flutter app "$clean".',
          toolName: 'create_flutter_project',
          arguments: {'project_name': clean},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }

    // K. Folder creation
    if (lower.contains('folder') || lower.contains('directory') || lower.startsWith('mkdir')) {
      if (lower.contains('organize')) {
        final target = _extractNameAfterKeywords(cmd, ['organize folder', 'organize']);
        steps.add(
          TaskStep(
            id: _generateId(),
            title: 'Organize Folder: ${target.isEmpty ? "Workspace" : target}',
            description: 'Sorting files into Images, Docs, Code, and Archives.',
            toolName: 'organize_folder',
            arguments: {'path': target.isEmpty ? '.' : target},
          ),
        );
        return (
          steps: steps,
          requiresConfirmation: true,
          reason: 'Organizing files moves them into categorized subfolders.',
        );
      }

      final name = _extractNameAfterKeywords(
        cmd,
        ['folder named', 'folder called', 'folder', 'directory named', 'directory', 'mkdir'],
      );
      final folderName = name.isNotEmpty ? name : 'New_Folder';
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Create Folder: $folderName',
          description: 'Creating directory "$folderName" in workspace.',
          toolName: 'create_folder',
          arguments: {'path': folderName},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }

    // L. Organize files
    if (lower.contains('organize')) {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Organize Workspace Files',
          description: 'Grouping files by category inside workspace.',
          toolName: 'organize_folder',
          arguments: {'path': '.'},
        ),
      );
      return (
        steps: steps,
        requiresConfirmation: true,
        reason: 'Organizing files moves them into subfolders.',
      );
    }

    // M. Rename file
    if (lower.contains('rename')) {
      final renameMatch = RegExp(
        r'rename\s+(?:file\s+)?["\x27]?([^\s"\x27]+)["\x27]?\s+(?:to|as)\s+["\x27]?([^\s"\x27]+)["\x27]?',
        caseSensitive: false,
      ).firstMatch(cmd);
      final oldName = renameMatch?.group(1) ?? 'test.txt';
      final newName = renameMatch?.group(2) ?? 'demo.txt';
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Rename "$oldName" -> "$newName"',
          description: 'Renaming file inside workspace.',
          toolName: 'rename_file',
          arguments: {'old_path': oldName, 'new_path': newName},
        ),
      );
      return (
        steps: steps,
        requiresConfirmation: true,
        reason: 'Renaming "$oldName" to "$newName" alters file references.',
      );
    }

    // N. File creation
    if (lower.contains('create file') || lower.contains('make a file') || lower.contains('new file')) {
      final name = _extractNameAfterKeywords(cmd, ['file named', 'file called', 'create file', 'new file', 'file']);
      final fileName = name.isEmpty ? 'notes.txt' : (name.contains('.') ? name : '$name.txt');
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Create File: $fileName',
          description: 'Creating "$fileName" in workspace.',
          toolName: 'create_file',
          arguments: {
            'path': fileName,
            'content': '// Created by AIT Desktop Assistant\n// Command: $originalCommand\n// Date: ${DateTime.now().toIso8601String()}\n',
          },
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }

    // O. List or Search files
    if (lower.contains('list') || lower.contains('show files') || lower == 'dir') {
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'List Workspace Directory',
          description: 'Reading files and folders.',
          toolName: 'list_directory',
          arguments: {'path': '.'},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }
    if (lower.contains('find file') || lower.contains('search file')) {
      final q = _extractQuery(cmd, ['search files for', 'search file', 'find file']);
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Search Files: $q',
          description: 'Searching workspace for "$q".',
          toolName: 'search_files',
          arguments: {'query': q, 'target_dir': '.'},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }

    // P. YouTube
    if (lower.contains('youtube') || lower.contains('lofi') || lower.contains('song') || lower.contains('music')) {
      final query = _extractQuery(cmd, ['youtube for', 'youtube', 'play', 'search for']);
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Search YouTube: ${query.isEmpty ? "Lofi beats" : query}',
          description: 'Opening YouTube search in browser.',
          toolName: 'search_youtube',
          arguments: {'query': query.isNotEmpty ? query : 'Lofi hip hop beats'},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }

    // Q. Web search or website
    if (lower.contains('google') || lower.startsWith('search ')) {
      final query = _extractQuery(cmd, ['search google for', 'search for', 'google', 'search']);
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Search Web: $query',
          description: 'Searching Google for "$query".',
          toolName: 'search_web',
          arguments: {'query': query.isNotEmpty ? query : cmd},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }

    if (lower.contains('http') ||
        lower.contains('.com') ||
        lower.contains('.org') ||
        lower.contains('.dev') ||
        lower.contains('website')) {
      final url = _extractUrl(cmd);
      steps.add(
        TaskStep(
          id: _generateId(),
          title: 'Open Website: $url',
          description: 'Launching $url in browser.',
          toolName: 'open_website',
          arguments: {'url': url},
        ),
      );
      return (steps: steps, requiresConfirmation: false, reason: null);
    }

    // R. Open / Launch applications
    if (lower.startsWith('open ') || lower.startsWith('launch ') || lower.startsWith('start ')) {
      final appQuery = cmd.replaceFirst(RegExp(r'^(open|launch|start)\s+', caseSensitive: false), '').trim();
      final appLow = appQuery.toLowerCase();
      String normalized = appQuery;
      if (appLow.contains('android studio') || appLow == 'studio') {
        normalized = 'android studio';
      } else if (appLow.contains('vs code') || appLow.contains('vscode')) {
        normalized = 'vscode';
      } else if (appLow.contains('chrome')) {
        normalized = 'chrome';
      } else if (appLow.contains('edge')) {
        normalized = 'edge';
      } else if (appLow.contains('notepad')) {
        normalized = 'notepad';
      } else if (appLow.contains('calc')) {
        normalized = 'calculator';
      } else if (appLow.contains('explorer') || appLow.contains('files')) {
        normalized = 'explorer';
      } else if (appLow.contains('terminal') || appLow.contains('cmd')) {
        normalized = 'terminal';
      } else if (appLow.contains('spotify')) {
        normalized = 'spotify';
      } else if (appLow.contains('settings')) {
        normalized = 'settings';
      } else if (appLow.contains('task manager')) {
        normalized = 'task manager';
      }

      if (normalized.isNotEmpty) {
        steps.add(
          TaskStep(
            id: _generateId(),
            title: 'Open $normalized',
            description: 'Launching $normalized on Windows.',
            toolName: 'open_application',
            arguments: {'app_name': normalized},
          ),
        );
      }
    }

    return (steps: steps, requiresConfirmation: requiresConfirmation, reason: reason);
  }

  static String _extractNameAfterKeywords(String text, List<String> keywords) {
    for (final kw in keywords) {
      final index = text.toLowerCase().indexOf(kw);
      if (index != -1) {
        var sub = text.substring(index + kw.length).trim();
        sub = sub
            .replaceAll(RegExp(r'\b(on my desktop|on desktop|in my documents|in workspace|named|called)\b', caseSensitive: false), '')
            .replaceAll('"', '')
            .replaceAll("'", '')
            .trim();
        final words = sub.split(RegExp(r'\s+'));
        if (words.isNotEmpty && words.first.isNotEmpty) {
          return words.first;
        }
      }
    }
    return '';
  }

  static String _extractQuery(String text, List<String> keywords) {
    for (final kw in keywords) {
      final index = text.toLowerCase().indexOf(kw);
      if (index != -1) {
        return text
            .substring(index + kw.length)
            .replaceAll('"', '')
            .replaceFirst(RegExp(r'^(for|to|about)\s+', caseSensitive: false), '')
            .trim();
      }
    }
    return text;
  }

  static String _extractUrl(String text) {
    final words = text.split(RegExp(r'\s+'));
    for (final word in words) {
      if (word.contains('.') && !word.endsWith('.')) {
        return word.replaceAll(RegExp(r'^[,(]+|[,)]+$'), '');
      }
    }
    return 'https://google.com';
  }
}
