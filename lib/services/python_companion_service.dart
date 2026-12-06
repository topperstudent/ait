import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class CompanionEvent {
  final String type;
  final Map<String, dynamic> data;

  CompanionEvent(this.type, this.data);
}

class PythonCompanionService {
  Process? _process;
  final StreamController<CompanionEvent> _eventController =
      StreamController<CompanionEvent>.broadcast();
  final Map<String, Completer<Map<String, dynamic>>> _pendingRpc = {};
  int _rpcCounter = 0;
  bool _isRunning = false;
  bool _isStarting = false;
  String? _lastError;

  Stream<CompanionEvent> get events => _eventController.stream;
  bool get isRunning => _isRunning;
  String? get lastError => _lastError;

  Future<bool> start() async {
    if (_isRunning || _isStarting || !Platform.isWindows) return _isRunning;
    _isStarting = true;

    try {
      final scriptPath = await _resolveCompanionScriptPath();
      if (scriptPath == null) {
        _lastError = 'Could not locate ait_companion.py';
        _isStarting = false;
        return false;
      }

      final pythonExe = await _findPythonExecutable();
      _process = await Process.start(
        pythonExe,
        ['-u', scriptPath],
        mode: ProcessStartMode.normal,
      );

      _isRunning = true;
      _lastError = null;

      _process!.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            _handleLine,
            onDone: () {
              _isRunning = false;
              _completeAllPendingWithError('Python companion exited.');
              _eventController.add(
                CompanionEvent('companion_stopped', {'reason': 'exited'}),
              );
            },
            onError: (e) {
              _isRunning = false;
              _lastError = e.toString();
            },
          );

      _process!.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((errLine) {
        if (errLine.trim().isNotEmpty) {
          debugPrint('[AIT Python stderr] $errLine');
        }
      });

      _isStarting = false;
      return true;
    } catch (e) {
      _lastError = 'Failed to start Python companion: $e';
      _isRunning = false;
      _isStarting = false;
      _eventController.add(
        CompanionEvent('voice_error', {'message': _lastError}),
      );
      return false;
    }
  }

  Future<String> _findPythonExecutable() async {
    for (final candidate in ['python', 'python3', 'py']) {
      try {
        final res = await Process.run('where', [candidate]);
        if (res.exitCode == 0) {
          return candidate;
        }
      } catch (_) {}
    }
    return 'python';
  }

  Future<String?> _resolveCompanionScriptPath() async {
    final localDev = File(
      '${Directory.current.path}${Platform.pathSeparator}python_engine${Platform.pathSeparator}ait_companion.py',
    );
    if (localDev.existsSync()) {
      return localDev.path;
    }

    try {
      final content = await rootBundle.loadString('python_engine/ait_companion.py');
      final baseDir = Platform.environment['LOCALAPPDATA'] ??
          Platform.environment['TEMP'] ??
          Directory.systemTemp.path;
      final dir = Directory('$baseDir${Platform.pathSeparator}ait_desktopmode');
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final target = File('${dir.path}${Platform.pathSeparator}ait_companion.py');
      target.writeAsStringSync(content);
      return target.path;
    } catch (_) {
      return null;
    }
  }

  void _handleLine(String line) {
    if (line.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(line) as Map<String, dynamic>;
      final type = decoded['type']?.toString() ?? 'unknown';
      if (type == 'rpc_result') {
        final id = decoded['id']?.toString();
        if (id != null && _pendingRpc.containsKey(id)) {
          final completer = _pendingRpc.remove(id)!;
          final result = (decoded['result'] as Map<String, dynamic>?) ?? {};
          completer.complete(result);
        }
      } else {
        _eventController.add(CompanionEvent(type, decoded));
      }
    } catch (e) {
      debugPrint('[AIT Python parse error] $e | line=$line');
    }
  }

  Future<Map<String, dynamic>> sendCommand(
    String cmd, [
    Map<String, dynamic>? args,
  ]) async {
    if (!_isRunning || _process == null) {
      final ok = await start();
      if (!ok || _process == null) {
        return {
          'success': false,
          'message': _lastError ?? 'Python companion engine is not running.',
        };
      }
    }

    _rpcCounter++;
    final id = 'rpc-$_rpcCounter';
    final completer = Completer<Map<String, dynamic>>();
    _pendingRpc[id] = completer;

    final payload = jsonEncode({
      'id': id,
      'cmd': cmd,
      'args': args ?? <String, dynamic>{},
    });

    try {
      _process!.stdin.writeln(payload);
      await _process!.stdin.flush();
    } catch (e) {
      _pendingRpc.remove(id);
      return {'success': false, 'message': 'Failed writing to companion: $e'};
    }

    return completer.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        _pendingRpc.remove(id);
        return {'success': false, 'message': 'Python companion timed out.'};
      },
    );
  }

  Future<void> setWakeWordEnabled(bool enabled) async {
    await sendCommand('set_wake_word', {'enabled': enabled});
  }

  Future<void> startListening({String mode = 'command'}) async {
    await sendCommand('start_listening', {'mode': mode});
  }

  Future<void> stopListening() async {
    await sendCommand('stop_listening');
  }

  Future<void> speak(String text, {int rate = 185}) async {
    if (text.trim().isEmpty) return;
    await sendCommand('speak', {'text': text, 'rate': rate});
  }

  Future<void> stopSpeaking() async {
    await sendCommand('stop_speaking');
  }

  Future<Map<String, dynamic>> runPcAction(
    String action, [
    Map<String, dynamic>? args,
  ]) async {
    final res = await sendCommand('pc_action', {
      'action': action,
      ...?args,
    });
    return res;
  }

  void _completeAllPendingWithError(String message) {
    for (final c in _pendingRpc.values) {
      if (!c.isCompleted) {
        c.complete({'success': false, 'message': message});
      }
    }
    _pendingRpc.clear();
  }

  void dispose() {
    try {
      _process?.stdin.writeln(jsonEncode({'cmd': 'shutdown'}));
      _process?.kill();
    } catch (_) {}
    _completeAllPendingWithError('Companion disposed.');
    _eventController.close();
  }
}
