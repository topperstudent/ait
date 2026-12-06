import 'dart:io';

class BrowserEngine {
  static Future<Map<String, dynamic>> openWebsite(String url) async {
    try {
      String formattedUrl = url.trim();
      if (!formattedUrl.startsWith('http://') && !formattedUrl.startsWith('https://')) {
        formattedUrl = 'https://$formattedUrl';
      }

      final result = await Process.run('cmd', ['/c', 'start', formattedUrl]);
      if (result.exitCode == 0 || result.exitCode == 1) {
        return {
          'success': true,
          'message': 'Opened website: $formattedUrl in default browser.',
          'url': formattedUrl,
        };
      } else {
        return {
          'success': false,
          'message': 'Failed to launch browser: ${result.stderr}',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Error launching website: ${e.toString()}',
      };
    }
  }

  static Future<Map<String, dynamic>> searchWeb(String query) async {
    final encoded = Uri.encodeComponent(query);
    final url = 'https://www.google.com/search?q=$encoded';
    return openWebsite(url);
  }

  static Future<Map<String, dynamic>> searchYouTube(String query) async {
    final encoded = Uri.encodeComponent(query);
    final url = 'https://www.youtube.com/results?search_query=$encoded';
    return openWebsite(url);
  }
}
