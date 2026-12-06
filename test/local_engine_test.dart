import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ait_desktopmode/automation/filesystem.dart';
import 'package:ait_desktopmode/ai/planner.dart';

void main() {
  group('AIT Local Engine Tests', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('ait_test_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('Create folder engine creates directory correctly', () {
      final res = FileSystemEngine.createFolder('TestHackathon', basePath: tempDir.path);
      expect(res['success'], isTrue);
      expect(Directory('${tempDir.path}\\TestHackathon').existsSync(), isTrue);
    });

    test('Create file engine creates text file with content', () {
      final res = FileSystemEngine.createFile('notes.txt', 'AIT Test Content', basePath: tempDir.path, overwrite: true);
      expect(res['success'], isTrue);
      final file = File('${tempDir.path}\\notes.txt');
      expect(file.existsSync(), isTrue);
      expect(file.readAsStringSync(), equals('AIT Test Content'));
    });

    test('Rename file engine renames created file', () {
      FileSystemEngine.createFile('old.txt', 'Data', basePath: tempDir.path, overwrite: true);
      final res = FileSystemEngine.renameFile('old.txt', 'new.txt', basePath: tempDir.path);
      expect(res['success'], isTrue);
      expect(File('${tempDir.path}\\new.txt').existsSync(), isTrue);
      expect(File('${tempDir.path}\\old.txt').existsSync(), isFalse);
    });

    test('Planner strips wake word and avoids bogus folders on greetings', () {
      final greeting = PlannerEngine.parsePlanFromLocalIntent('Hey AIT');
      expect(greeting.isConversationalOnly, isTrue);
      expect(greeting.steps, isEmpty);

      final plan = PlannerEngine.parsePlanFromLocalIntent('Hey AIT, create a folder named Hackathon on my desktop');
      expect(plan.isConversationalOnly, isFalse);
      expect(plan.steps.first.toolName, equals('create_folder'));
      expect(plan.steps.first.arguments['path'], equals('Hackathon'));
    });

    test('Planner parses Win+H dictation and PC control commands', () {
      final dict = PlannerEngine.parsePlanFromLocalIntent('type Hello from AIT');
      expect(dict.steps.first.toolName, equals('type_text'));
      expect(dict.steps.first.arguments['text'], equals('Hello from AIT'));

      final shot = PlannerEngine.parsePlanFromLocalIntent('take a screenshot');
      expect(shot.steps.first.toolName, equals('take_screenshot'));

      final stat = PlannerEngine.parsePlanFromLocalIntent('check battery and cpu');
      expect(stat.steps.first.toolName, equals('system_status'));

      final del = PlannerEngine.parsePlanFromLocalIntent('delete old.txt');
      expect(del.steps.first.toolName, equals('delete_item'));
      expect(del.requiresUserConfirmation, isTrue);
    });
  });
}
