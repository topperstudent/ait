import 'dart:async';
import '../ux/app_state.dart';
import '../ux/task_state.dart';
import '../ai/claude_service.dart';
import '../ai/planner.dart';
import '../automation/windows_bridge.dart';
import '../services/python_companion_service.dart';
import '../services/desktop_window_service.dart';
import 'firebase_service.dart';

class TaskService {
  final AppStateNotifier appState;
  final TaskStateNotifier taskState;
  final PythonCompanionService companionService;
  final DesktopWindowService desktopWindowService;
  late final WindowsBridgeEngine bridgeEngine;
  final FirebaseService firebaseService = FirebaseService();

  StreamSubscription<CompanionEvent>? _companionSub;
  StreamSubscription<String>? _hotkeySub;
  StreamSubscription<String>? _traySub;

  TaskService({
    required this.appState,
    required this.taskState,
    required this.companionService,
    required this.desktopWindowService,
  }) {
    bridgeEngine = WindowsBridgeEngine(
      companion: companionService,
      windowService: desktopWindowService,
    );
    _bindNativeAndVoiceStreams();
  }

  Future<void> initializeEngine() async {
    desktopWindowService.init();
    final started = await companionService.start();
    if (started) {
      await companionService.setWakeWordEnabled(appState.wakeWordEnabled);
    }
  }

  void _bindNativeAndVoiceStreams() {
    _hotkeySub = desktopWindowService.onGlobalHotkey.listen((action) {
      if (action == 'voice_wake') {
        toggleVoiceCapture();
      }
    });

    _traySub = desktopWindowService.onTrayAction.listen((action) {
      if (action == 'open_chat') {
        appState.setViewMode(AppViewMode.expandedChat);
      } else if (action == 'toggle_float') {
        appState.toggleFloatingMode();
      } else if (action == 'voice_listen') {
        toggleVoiceCapture();
      }
    });

    _companionSub = companionService.events.listen((event) {
      switch (event.type) {
        case 'voice_ready':
          appState.setMicReady(
            available: event.data['available'] == true,
            device: event.data['device']?.toString(),
            error: event.data['error']?.toString(),
          );
          break;

        case 'audio_level':
          final lvl = (event.data['level'] as num?)?.toDouble() ?? 0.0;
          appState.updateAudioLevel(lvl);
          break;

        case 'listening_state':
          final active = event.data['active'] == true;
          final mode = event.data['mode']?.toString() ?? 'idle';
          if (active) {
            appState.startVoiceListening();
          } else if (mode == 'transcribing') {
            appState.setTranscribing(true);
          } else {
            appState.stopVoiceListening();
          }
          break;

        case 'transcript':
          final text = event.data['text']?.toString() ?? '';
          final mode = event.data['mode']?.toString() ?? 'command';
          if (text.trim().isEmpty) {
            appState.setRecognizedTranscript('', openReviewBar: false);
          } else if (mode == 'dictate' || appState.dictateToCursor) {
            // Win+H style: immediately type/paste into the active PC window!
            appState.setRecognizedTranscript(text, openReviewBar: false);
            executeCommand('type $text', fromVoice: true);
          } else {
            // Show recognized speech in correction bar before executing
            appState.setRecognizedTranscript(text, openReviewBar: true);
          }
          break;

        case 'wake_detected':
          final command = event.data['command']?.toString().trim() ?? '';
          desktopWindowService.restoreWindow();
          if (command.isNotEmpty) {
            if (appState.dictateToCursor) {
              executeCommand('type $command', fromVoice: true);
            } else {
              // Execute spoken wake-word command directly!
              executeCommand(command, fromVoice: true);
            }
          } else {
            if (appState.ttsEnabled) {
              companionService.speak('Yes, I am listening.', rate: appState.ttsRate);
            }
            startVoiceCapture();
          }
          break;

        case 'tts_state':
          appState.setSpeaking(event.data['speaking'] == true);
          break;

        case 'voice_error':
          appState.setVoiceError(
            event.data['message']?.toString() ?? 'Voice engine error.',
          );
          break;
      }
    });
  }

  Future<void> toggleVoiceCapture() async {
    if (!appState.voiceActivationEnabled) {
      appState.setVoiceError('Voice activation is disabled in Settings.');
      return;
    }
    if (appState.isListening) {
      await stopVoiceCapture();
    } else {
      await startVoiceCapture();
    }
  }

  Future<void> startVoiceCapture() async {
    appState.startVoiceListening();
    await companionService.startListening(
      mode: appState.dictateToCursor ? 'dictate' : 'command',
    );
  }

  Future<void> stopVoiceCapture() async {
    await companionService.stopListening();
    appState.stopVoiceListening();
  }

  Future<void> setWakeWordEnabled(bool enabled) async {
    appState.updateSettings(wakeWordEnabled: enabled);
    await companionService.setWakeWordEnabled(enabled);
  }

  Future<void> executeCommand(
    String commandText, {
    bool fromVoice = false,
  }) async {
    final trimmed = commandText.trim();
    if (trimmed.isEmpty) return;

    bridgeEngine.resetCancellation();
    appState.clearPendingTranscript();

    // 1. Add user message
    appState.addMessage(
      ChatMessage(
        id: 'user-${DateTime.now().millisecondsSinceEpoch}',
        sender: 'user',
        text: trimmed,
        isVoiceMessage: fromVoice,
      ),
    );

    // 2. Thinking status (now works even before startTask!)
    taskState.setGlobalStatus(
      TaskStatus.thinking,
      message: 'Understanding request...',
    );

    // 3. AI Brain generates plan (Claude API or smart local planner)
    final claude = ClaudeService(
      apiKey: appState.claudeApiKey,
      model: appState.claudeModel,
      useFirebaseProxy: appState.useFirebaseProxy,
    );

    final ExecutionPlan plan = await claude.generatePlan(trimmed);

    // 4. Conversational response (greetings, Q&A, help) -> reply cleanly without fake folders!
    if (plan.isConversationalOnly) {
      final reply = plan.conversationalReply ?? 'Ready to help.';
      taskState.setGlobalStatus(TaskStatus.idle, message: 'Ready');
      appState.addMessage(
        ChatMessage(
          id: 'ait-${DateTime.now().millisecondsSinceEpoch}',
          sender: 'ait',
          text: reply,
        ),
      );
      if (appState.ttsEnabled && fromVoice) {
        unawaited(companionService.speak(reply, rate: appState.ttsRate));
      }
      return;
    }

    // 5. Register task
    taskState.startTask(plan.id, trimmed, plan.steps);

    // 6. Safety confirmation gate ONLY when destructive/sensitive!
    if (plan.requiresUserConfirmation) {
      taskState.updateTaskStatus(
        TaskStatus.awaitingConfirmation,
        message: plan.confirmationReason ?? 'Confirm sensitive action',
        payload: {
          'planId': plan.id,
          'reason':
              plan.confirmationReason ?? 'Operation requires user approval.',
          'steps': plan.steps.map((s) => s.title).toList(),
        },
      );
      if (appState.ttsEnabled && fromVoice) {
        unawaited(
          companionService.speak(
            plan.confirmationReason ?? 'Please confirm to proceed.',
            rate: appState.ttsRate,
          ),
        );
      }
      return;
    }

    // 7. Execute steps locally
    await runPlanSteps(plan, speakResult: fromVoice);
  }

  Future<void> confirmAndProceed() async {
    final activeTask = taskState.activeTask;
    if (activeTask == null) return;
    appState.setPendingConfirmation(null);

    final pendingSteps =
        activeTask.steps.where((s) => !s.isCompleted).toList();
    // Mark overwrite allowed if resuming after overwrite confirmation
    for (final s in pendingSteps) {
      if (s.toolName == 'create_file') {
        s.arguments['overwrite'] = true;
      }
    }

    final plan = ExecutionPlan(
      id: activeTask.id,
      userCommand: activeTask.userCommand,
      steps: activeTask.steps,
    );

    await runPlanSteps(plan, startIndex: activeTask.currentStepIndex);
  }

  Future<void> cancelTask() async {
    bridgeEngine.cancelCurrentExecution();
    taskState.emergencyStop();
    appState.setPendingConfirmation(null);
    unawaited(companionService.stopSpeaking());
  }

  Future<void> runPlanSteps(
    ExecutionPlan plan, {
    int startIndex = 0,
    bool speakResult = false,
  }) async {
    taskState.updateTaskStatus(
      TaskStatus.executing,
      message: 'Executing ${plan.steps.length} step(s)...',
    );

    bool allSuccess = true;
    final results = <String>[];

    for (int i = startIndex; i < plan.steps.length; i++) {
      if (taskState.activeTask?.status == TaskStatus.cancelled) {
        return;
      }

      final step = plan.steps[i];
      if (step.isCompleted) continue;

      taskState.updateStepProgress(
        stepIndex: i,
        isRunning: true,
        isCompleted: false,
        isFailed: false,
        message: 'Running: ${step.title}',
      );

      await Future.delayed(const Duration(milliseconds: 180));

      final result = await bridgeEngine.executeStep(
        step: step,
        approvedBasePath: appState.approvedBasePath,
        requireConfirmationOnOverwrite: appState.requireConfirmationOnOverwrite,
      );

      if (result['requiresConfirmation'] == true) {
        taskState.updateStepProgress(
          stepIndex: i,
          isRunning: false,
          isCompleted: false,
          isFailed: false,
          message: result['message']?.toString(),
        );
        taskState.updateTaskStatus(
          TaskStatus.awaitingConfirmation,
          message: result['message']?.toString() ?? 'Confirmation required',
          payload: {
            'stepIndex': i,
            'reason': result['message'],
          },
        );
        return;
      }

      if (result['success'] == true) {
        final msg = result['message']?.toString() ?? 'Done';
        results.add(msg);
        taskState.updateStepProgress(
          stepIndex: i,
          isRunning: false,
          isCompleted: true,
          isFailed: false,
          message: msg,
          resultPath: result['path']?.toString(),
        );
      } else {
        allSuccess = false;
        final err = result['message']?.toString() ?? 'Step failed';
        results.add('Failed: $err');
        taskState.updateStepProgress(
          stepIndex: i,
          isRunning: false,
          isCompleted: false,
          isFailed: true,
          message: err,
        );
        break;
      }
    }

    if (taskState.activeTask?.status == TaskStatus.cancelled) {
      return;
    }

    final finalSummary = results.join('\n');
    if (allSuccess) {
      final fullReply = plan.conversationalReply != null
          ? '${plan.conversationalReply}\n\n$finalSummary'
          : finalSummary;

      taskState.updateTaskStatus(
        TaskStatus.completed,
        message: fullReply,
        progress: 1.0,
      );

      if (appState.ttsEnabled && speakResult && results.isNotEmpty) {
        unawaited(
          companionService.speak(results.first, rate: appState.ttsRate),
        );
      }

      unawaited(
        firebaseService.backupTaskHistory(
          taskId: plan.id,
          userCommand: plan.userCommand,
          status: 'COMPLETED',
          summary: finalSummary,
          createdAt: DateTime.now(),
        ),
      );
    } else {
      taskState.updateTaskStatus(
        TaskStatus.failed,
        message: finalSummary,
      );
      if (appState.ttsEnabled && speakResult) {
        unawaited(
          companionService.speak(
            'Sorry, the task could not be completed.',
            rate: appState.ttsRate,
          ),
        );
      }
    }
  }

  void dispose() {
    _companionSub?.cancel();
    _hotkeySub?.cancel();
    _traySub?.cancel();
  }
}
