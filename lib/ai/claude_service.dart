import 'dart:convert';
import 'dart:io';
import '../ux/task_state.dart';
import 'tool_registry.dart';
import 'planner.dart';

class ClaudeService {
  final String apiKey;
  final String model;
  final bool useFirebaseProxy;
  final String firebaseProxyUrl;

  ClaudeService({
    required this.apiKey,
    this.model = 'claude-3-5-sonnet-20241022',
    this.useFirebaseProxy = false,
    this.firebaseProxyUrl =
        'https://us-central1-ait-desktop.cloudfunctions.net/claudeProxy',
  });

  Future<ExecutionPlan> generatePlan(String userCommand) async {
    if (apiKey.isEmpty && !useFirebaseProxy) {
      return PlannerEngine.parsePlanFromLocalIntent(userCommand);
    }

    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
      final Uri uri = useFirebaseProxy
          ? Uri.parse(firebaseProxyUrl)
          : Uri.parse('https://api.anthropic.com/v1/messages');

      final request = await client.postUrl(uri);
      request.headers.set('content-type', 'application/json');
      if (!useFirebaseProxy) {
        request.headers.set('x-api-key', apiKey);
        request.headers.set('anthropic-version', '2023-06-01');
      }

      final body = {
        'model': model,
        'max_tokens': 1024,
        'system':
            '''You are AIT, a sleek Windows desktop automation AI assistant.
If the user is greeting you or asking a conversational question, answer concisely in plain text without invoking tools.
If the user wants to control their PC or automate tasks, invoke the provided structured tools in order.
Never output raw shell commands or ask the user to run scripts manually. Stop before purchases, payments, or final external submissions.''',
        'tools': ToolRegistry.toClaudeToolsJson(),
        'messages': [
          {
            'role': 'user',
            'content': userCommand,
          }
        ],
      };

      request.write(jsonEncode(body));
      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();
      client.close();

      if (response.statusCode == 200) {
        final data = jsonDecode(responseBody) as Map<String, dynamic>;
        return _parseClaudeResponse(userCommand, data);
      } else {
        return PlannerEngine.parsePlanFromLocalIntent(userCommand);
      }
    } catch (_) {
      return PlannerEngine.parsePlanFromLocalIntent(userCommand);
    }
  }

  ExecutionPlan _parseClaudeResponse(
    String userCommand,
    Map<String, dynamic> data,
  ) {
    final contentList = data['content'] as List? ?? [];
    final textParts = <String>[];
    final steps = <TaskStep>[];
    bool requiresConfirmation = false;
    String? confirmationReason;
    int counter = 0;

    for (final block in contentList) {
      if (block is! Map) continue;
      final type = block['type'];
      if (type == 'text') {
        final txt = block['text']?.toString().trim() ?? '';
        if (txt.isNotEmpty) textParts.add(txt);
      } else if (type == 'tool_use') {
        counter++;
        final toolName = block['name']?.toString() ?? '';
        final rawInput = block['input'];
        final args = rawInput is Map
            ? Map<String, dynamic>.from(rawInput)
            : <String, dynamic>{};

        final danger = ToolRegistry.dangerForTool(toolName);
        if (danger == DangerLevel.high) {
          requiresConfirmation = true;
          confirmationReason ??= 'Tool "$toolName" is a sensitive action.';
        }

        steps.add(
          TaskStep(
            id: 'claude-${DateTime.now().millisecondsSinceEpoch}-$counter',
            title: _prettyToolTitle(toolName, args),
            description: 'Planned by Claude ($toolName)',
            toolName: toolName,
            arguments: args,
          ),
        );
      }
    }

    if (steps.isEmpty) {
      final reply = textParts.join('\n').trim();
      if (reply.isNotEmpty) {
        return ExecutionPlan(
          id: 'claude-chat-${DateTime.now().millisecondsSinceEpoch}',
          userCommand: userCommand,
          steps: const [],
          isConversationalOnly: true,
          conversationalReply: reply,
        );
      }
      return PlannerEngine.parsePlanFromLocalIntent(userCommand);
    }

    return ExecutionPlan(
      id: 'claude-plan-${DateTime.now().millisecondsSinceEpoch}',
      userCommand: userCommand,
      steps: steps,
      requiresUserConfirmation: requiresConfirmation,
      confirmationReason: confirmationReason,
      conversationalReply: textParts.isNotEmpty ? textParts.join('\n') : null,
    );
  }

  String _prettyToolTitle(String toolName, Map<String, dynamic> args) {
    final formatted = toolName.replaceAll('_', ' ');
    final cap = formatted[0].toUpperCase() + formatted.substring(1);
    final detail = args['path'] ??
        args['app_name'] ??
        args['url'] ??
        args['query'] ??
        args['text'] ??
        args['power_action'] ??
        args['volume_action'];
    return detail != null ? '$cap: $detail' : cap;
  }
}
