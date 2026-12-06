import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';

class DesktopWindowService {
  static const MethodChannel _channel = MethodChannel('ait/desktop');

  final StreamController<String> _globalHotkeyController =
      StreamController<String>.broadcast();
  final StreamController<String> _trayActionController =
      StreamController<String>.broadcast();

  Stream<String> get onGlobalHotkey => _globalHotkeyController.stream;
  Stream<String> get onTrayAction => _trayActionController.stream;

  bool _initialized = false;

  void init() {
    if (_initialized) return;
    _initialized = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onGlobalHotkey') {
        final action = call.arguments?.toString() ?? 'voice_wake';
        _globalHotkeyController.add(action);
      } else if (call.method == 'onTrayAction') {
        final action = call.arguments?.toString() ?? 'restore';
        _trayActionController.add(action);
      }
    });
  }

  Future<void> setWindowMode(String mode) async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod('setWindowMode', {'mode': mode});
    } catch (_) {}
  }

  Future<void> startDragging() async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod('startDragging');
    } catch (_) {}
  }

  Future<void> minimizeWindow() async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod('minimizeWindow');
    } catch (_) {}
  }

  Future<void> hideToTray() async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod('hideToTray');
    } catch (_) {}
  }

  Future<void> restoreWindow() async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod('restoreWindow');
    } catch (_) {}
  }

  Future<void> closeApp() async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod('closeApp');
    } catch (_) {}
  }

  Future<void> sendMediaKey(String action) async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod('sendMediaKey', {'action': action});
    } catch (_) {}
  }

  Future<bool> setAutoLaunch(bool enabled) async {
    if (!Platform.isWindows) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'setAutoLaunch',
        {'enabled': enabled},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _globalHotkeyController.close();
    _trayActionController.close();
  }
}
