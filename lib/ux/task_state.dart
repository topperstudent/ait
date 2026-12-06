import 'dart:async';
import 'package:flutter/foundation.dart';

enum TaskStatus {
  idle,
  listening,
  thinking,
  planning,
  awaitingConfirmation,
  executing,
  completed,
  failed,
  cancelled,
}

class ActivityLogEntry {
  final DateTime timestamp;
  final String message;
  final String level; // 'info' | 'success' | 'warning' | 'error'

  ActivityLogEntry({
    required this.message,
    this.level = 'info',
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

class TaskStep {
  final String id;
  final String title;
  final String description;
  final String toolName;
  final Map<String, dynamic> arguments;
  bool isCompleted;
  bool isFailed;
  bool isRunning;
  String? resultMessage;
  String? resultPath;

  TaskStep({
    required this.id,
    required this.title,
    required this.description,
    required this.toolName,
    required this.arguments,
    this.isCompleted = false,
    this.isFailed = false,
    this.isRunning = false,
    this.resultMessage,
    this.resultPath,
  });
}

class ExecutionEvent {
  final TaskStatus status;
  final String message;
  final double progress;
  final int currentStepIndex;
  final TaskStep? currentStep;
  final Map<String, dynamic>? payload;
  final DateTime timestamp;

  ExecutionEvent({
    required this.status,
    required this.message,
    required this.progress,
    required this.currentStepIndex,
    this.currentStep,
    this.payload,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

class TaskModel {
  final String id;
  final String userCommand;
  final List<TaskStep> steps;
  TaskStatus status;
  int currentStepIndex;
  double progress;
  String? resultSummary;
  final DateTime createdAt;
  DateTime? completedAt;

  TaskModel({
    required this.id,
    required this.userCommand,
    required this.steps,
    this.status = TaskStatus.idle,
    this.currentStepIndex = 0,
    this.progress = 0.0,
    this.resultSummary,
    DateTime? createdAt,
    this.completedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  int get completedStepCount => steps.where((s) => s.isCompleted).length;
  int get totalStepCount => steps.length;
}

class TaskStateNotifier extends ChangeNotifier {
  TaskModel? _activeTask;
  TaskStatus _globalStatus = TaskStatus.idle;
  String _statusMessage = 'Ready';
  final List<TaskModel> _taskHistory = [];
  final List<ActivityLogEntry> _activityLog = [];
  final _eventController = StreamController<ExecutionEvent>.broadcast();

  TaskModel? get activeTask => _activeTask;
  TaskStatus get globalStatus => _globalStatus;
  String get statusMessage => _statusMessage;
  List<TaskModel> get taskHistory => List.unmodifiable(_taskHistory);
  List<ActivityLogEntry> get activityLog => List.unmodifiable(_activityLog);
  Stream<ExecutionEvent> get eventStream => _eventController.stream;

  bool get isTaskRunning =>
      _globalStatus == TaskStatus.executing ||
      _globalStatus == TaskStatus.planning ||
      _globalStatus == TaskStatus.thinking ||
      _globalStatus == TaskStatus.awaitingConfirmation;

  void log(String message, {String level = 'info'}) {
    _activityLog.insert(0, ActivityLogEntry(message: message, level: level));
    if (_activityLog.length > 100) {
      _activityLog.removeLast();
    }
    notifyListeners();
  }

  void setGlobalStatus(TaskStatus status, {String? message}) {
    _globalStatus = status;
    if (message != null) _statusMessage = message;
    if (_activeTask != null &&
        (status == TaskStatus.thinking || status == TaskStatus.listening)) {
      // keep active task intact unless replacing it
    }
    notifyListeners();
  }

  void startTask(String id, String userCommand, List<TaskStep> steps) {
    _activeTask = TaskModel(
      id: id,
      userCommand: userCommand,
      steps: steps,
      status: TaskStatus.planning,
      progress: 0.05,
    );
    _globalStatus = TaskStatus.planning;
    _statusMessage = 'Plan ready (${steps.length} steps)';
    log('Planned "${userCommand}" (${steps.length} step(s))');
    notifyListeners();
    emitEvent(
      status: TaskStatus.planning,
      message: 'Generated execution plan with ${steps.length} step(s).',
      progress: 0.05,
      currentStepIndex: 0,
    );
  }

  void updateTaskStatus(
    TaskStatus status, {
    String? message,
    double? progress,
    Map<String, dynamic>? payload,
  }) {
    _globalStatus = status;
    if (message != null) _statusMessage = message;

    if (_activeTask == null) {
      notifyListeners();
      emitEvent(
        status: status,
        message: message ?? status.name,
        progress: progress ?? 0.0,
        currentStepIndex: 0,
        payload: payload,
      );
      return;
    }

    _activeTask!.status = status;
    if (progress != null) _activeTask!.progress = progress;
    if (status == TaskStatus.completed ||
        status == TaskStatus.failed ||
        status == TaskStatus.cancelled) {
      _activeTask!.completedAt = DateTime.now();
      _activeTask!.resultSummary =
          message ?? 'Task finished (${status.name})';
      _taskHistory.insert(0, _activeTask!);
      log(
        '${status.name.toUpperCase()}: ${_activeTask!.userCommand}',
        level: status == TaskStatus.completed
            ? 'success'
            : (status == TaskStatus.failed ? 'error' : 'warning'),
      );
    }
    notifyListeners();

    emitEvent(
      status: status,
      message: message ?? 'Status updated to ${status.name}',
      progress: _activeTask!.progress,
      currentStepIndex: _activeTask!.currentStepIndex,
      payload: payload,
    );
  }

  void updateStepProgress({
    required int stepIndex,
    required bool isRunning,
    required bool isCompleted,
    required bool isFailed,
    String? message,
    String? resultPath,
  }) {
    if (_activeTask == null ||
        stepIndex < 0 ||
        stepIndex >= _activeTask!.steps.length) {
      return;
    }

    final step = _activeTask!.steps[stepIndex];
    step.isRunning = isRunning;
    step.isCompleted = isCompleted;
    step.isFailed = isFailed;
    if (message != null) step.resultMessage = message;
    if (resultPath != null) step.resultPath = resultPath;

    _activeTask!.currentStepIndex = stepIndex;
    _activeTask!.progress = ((stepIndex + (isCompleted ? 1 : 0.35)) /
            _activeTask!.steps.length)
        .clamp(0.0, 1.0);
    _statusMessage = isRunning
        ? step.title
        : (message ?? step.title);

    if (isCompleted) {
      log('Step done: ${step.title} — ${message ?? "OK"}', level: 'success');
    } else if (isFailed) {
      log('Step failed: ${step.title} — ${message ?? "Error"}', level: 'error');
    }

    notifyListeners();

    emitEvent(
      status: isFailed ? TaskStatus.failed : TaskStatus.executing,
      message: message ?? 'Step "${step.title}" updated.',
      progress: _activeTask!.progress,
      currentStepIndex: stepIndex,
      currentStep: step,
    );
  }

  void emergencyStop() {
    _globalStatus = TaskStatus.cancelled;
    _statusMessage = 'Stopped by user';

    if (_activeTask == null) {
      notifyListeners();
      return;
    }
    _activeTask!.status = TaskStatus.cancelled;
    _activeTask!.resultSummary = 'Emergency stop triggered by user.';
    _activeTask!.completedAt = DateTime.now();
    for (final step in _activeTask!.steps) {
      if (step.isRunning) {
        step.isRunning = false;
        step.isFailed = true;
        step.resultMessage = 'Aborted by user.';
      }
    }
    _taskHistory.insert(0, _activeTask!);
    log('EMERGENCY STOP triggered by user.', level: 'warning');
    notifyListeners();

    emitEvent(
      status: TaskStatus.cancelled,
      message: 'EMERGENCY STOP: Task execution halted.',
      progress: _activeTask!.progress,
      currentStepIndex: _activeTask!.currentStepIndex,
    );
  }

  void emitEvent({
    required TaskStatus status,
    required String message,
    required double progress,
    required int currentStepIndex,
    TaskStep? currentStep,
    Map<String, dynamic>? payload,
  }) {
    if (_eventController.isClosed) return;
    _eventController.add(
      ExecutionEvent(
        status: status,
        message: message,
        progress: progress,
        currentStepIndex: currentStepIndex,
        currentStep: currentStep,
        payload: payload,
      ),
    );
  }

  @override
  void dispose() {
    _eventController.close();
    super.dispose();
  }
}
