enum DangerLevel {
  safe,
  medium,
  high,
}

class ToolDefinition {
  final String name;
  final String description;
  final Map<String, dynamic> inputSchema;
  final DangerLevel dangerLevel;

  const ToolDefinition({
    required this.name,
    required this.description,
    required this.inputSchema,
    this.dangerLevel = DangerLevel.safe,
  });
}

class ToolRegistry {
  static const List<ToolDefinition> tools = [
    ToolDefinition(
      name: 'create_folder',
      description: 'Creates a new directory/folder at the specified path relative to approved workspace.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'path': {'type': 'string', 'description': 'Folder path or name to create.'},
        },
        'required': ['path'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'create_file',
      description: 'Creates a file with specified text content at a given path.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'path': {'type': 'string', 'description': 'File relative path or filename.'},
          'content': {'type': 'string', 'description': 'Text content of the file.'},
          'overwrite': {'type': 'boolean', 'description': 'Whether to overwrite if file exists.'},
        },
        'required': ['path', 'content'],
      },
      dangerLevel: DangerLevel.medium,
    ),
    ToolDefinition(
      name: 'list_directory',
      description: 'Lists all files and subdirectories inside a directory.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'path': {'type': 'string', 'description': 'Target directory path.'},
        },
        'required': ['path'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'rename_file',
      description: 'Renames or moves a file or folder.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'old_path': {'type': 'string', 'description': 'Original path.'},
          'new_path': {'type': 'string', 'description': 'New path.'},
        },
        'required': ['old_path', 'new_path'],
      },
      dangerLevel: DangerLevel.medium,
    ),
    ToolDefinition(
      name: 'organize_folder',
      description: 'Organizes files in a directory into categorized subfolders (Images, Documents, Code, Archives, Media).',
      inputSchema: {
        'type': 'object',
        'properties': {
          'path': {'type': 'string', 'description': 'Directory path to organize.'},
        },
        'required': ['path'],
      },
      dangerLevel: DangerLevel.medium,
    ),
    ToolDefinition(
      name: 'delete_item',
      description: 'Deletes a file or empty/non-empty folder inside the approved workspace. Always requires confirmation.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'path': {'type': 'string', 'description': 'Path of file or folder to delete.'},
        },
        'required': ['path'],
      },
      dangerLevel: DangerLevel.high,
    ),
    ToolDefinition(
      name: 'search_files',
      description: 'Searches for files matching a keyword in a target directory.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'query': {'type': 'string', 'description': 'Search query/keyword.'},
          'target_dir': {'type': 'string', 'description': 'Target folder path to search.'},
        },
        'required': ['query'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'open_application',
      description: 'Opens an installed Windows application such as Notepad, Calculator, VS Code, Android Studio, Chrome, Edge, Spotify, Terminal, Settings.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'app_name': {'type': 'string', 'description': 'Application name or executable.'},
          'target_path': {'type': 'string', 'description': 'Optional project or file path.'},
        },
        'required': ['app_name'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'open_website',
      description: 'Opens a web URL in the default Windows web browser.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'url': {'type': 'string', 'description': 'Web address to open.'},
        },
        'required': ['url'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'search_web',
      description: 'Searches Google in the default browser.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'query': {'type': 'string', 'description': 'Search query.'},
        },
        'required': ['query'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'search_youtube',
      description: 'Searches YouTube for videos or music.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'query': {'type': 'string', 'description': 'Song name or search query.'},
        },
        'required': ['query'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'media_control',
      description: 'Controls system media playback (play_pause, next, previous, stop).',
      inputSchema: {
        'type': 'object',
        'properties': {
          'action': {'type': 'string', 'enum': ['play_pause', 'next', 'previous', 'stop']},
        },
        'required': ['action'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'type_text',
      description: 'Types or pastes dictated text directly into the currently focused PC window (Win+H style).',
      inputSchema: {
        'type': 'object',
        'properties': {
          'text': {'type': 'string', 'description': 'Text to type into active window.'},
          'press_enter': {'type': 'boolean', 'description': 'Press Enter after typing.'},
        },
        'required': ['text'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'press_hotkey',
      description: 'Presses a keyboard shortcut on Windows (e.g. ["ctrl", "c"] or ["alt", "tab"]).',
      inputSchema: {
        'type': 'object',
        'properties': {
          'keys': {
            'type': 'array',
            'items': {'type': 'string'},
          },
        },
        'required': ['keys'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'system_volume',
      description: 'Adjusts Windows system speaker volume (up, down, mute).',
      inputSchema: {
        'type': 'object',
        'properties': {
          'volume_action': {'type': 'string', 'enum': ['up', 'down', 'mute']},
          'steps': {'type': 'integer'},
        },
        'required': ['volume_action'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'set_brightness',
      description: 'Sets laptop screen brightness percentage (10-100).',
      inputSchema: {
        'type': 'object',
        'properties': {
          'level': {'type': 'integer'},
        },
        'required': ['level'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'take_screenshot',
      description: 'Captures a screenshot of the PC screen and saves it as PNG.',
      inputSchema: {
        'type': 'object',
        'properties': {},
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'window_control',
      description: 'Manages open Windows applications (list, focus, minimize, maximize, close, show_desktop).',
      inputSchema: {
        'type': 'object',
        'properties': {
          'window_action': {
            'type': 'string',
            'enum': ['list', 'focus', 'minimize', 'maximize', 'close', 'show_desktop'],
          },
          'title': {'type': 'string', 'description': 'Window title substring.'},
        },
        'required': ['window_action'],
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'system_status',
      description: 'Reads live laptop battery, CPU, RAM, and active window info.',
      inputSchema: {
        'type': 'object',
        'properties': {},
      },
      dangerLevel: DangerLevel.safe,
    ),
    ToolDefinition(
      name: 'power_action',
      description: 'Performs PC power actions (lock, sleep, shutdown, restart). Destructive actions require confirmation.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'power_action': {'type': 'string', 'enum': ['lock', 'sleep', 'shutdown', 'restart']},
        },
        'required': ['power_action'],
      },
      dangerLevel: DangerLevel.high,
    ),
    ToolDefinition(
      name: 'create_flutter_project',
      description: 'Creates a Flutter project boilerplate in the approved workspace.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'project_name': {'type': 'string', 'description': 'Name of the Flutter project.'},
        },
        'required': ['project_name'],
      },
      dangerLevel: DangerLevel.medium,
    ),
  ];

  static DangerLevel dangerForTool(String name) {
    for (final t in tools) {
      if (t.name == name) return t.dangerLevel;
    }
    return DangerLevel.medium;
  }

  static List<Map<String, dynamic>> toClaudeToolsJson() {
    return tools
        .map((t) => {
              'name': t.name,
              'description': t.description,
              'input_schema': t.inputSchema,
            })
        .toList();
  }
}
