import 'dart:convert';
import 'dart:io';

class FirebaseService {
  final String firestoreProjectUrl;

  FirebaseService({this.firestoreProjectUrl = ''});

  Future<bool> backupTaskHistory({
    required String taskId,
    required String userCommand,
    required String status,
    required String summary,
    required DateTime createdAt,
  }) async {
    if (firestoreProjectUrl.isEmpty) return false;

    try {
      final client = HttpClient();
      final Uri uri = Uri.parse('$firestoreProjectUrl/documents/task_history');
      final request = await client.postUrl(uri);
      request.headers.set('content-type', 'application/json');

      final payload = {
        'fields': {
          'taskId': {'stringValue': taskId},
          'userCommand': {'stringValue': userCommand},
          'status': {'stringValue': status},
          'summary': {'stringValue': summary},
          'createdAt': {'stringValue': createdAt.toIso8601String()},
          'platform': {'stringValue': 'Windows Desktop'},
        }
      };

      request.write(jsonEncode(payload));
      final response = await request.close();
      client.close();
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  Future<bool> backupUserSettings({
    required Map<String, dynamic> settings,
  }) async {
    if (firestoreProjectUrl.isEmpty) return false;

    try {
      final client = HttpClient();
      final Uri uri = Uri.parse('$firestoreProjectUrl/documents/user_settings/preferences');
      final request = await client.patchUrl(uri);
      request.headers.set('content-type', 'application/json');

      final fields = <String, Map<String, String>>{};
      settings.forEach((key, value) {
        fields[key] = {'stringValue': value.toString()};
      });

      request.write(jsonEncode({'fields': fields}));
      final response = await request.close();
      client.close();
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}
