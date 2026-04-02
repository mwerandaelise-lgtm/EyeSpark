// lib/services/claude_service.dart
// ─────────────────────────────────────────────────────────────
// Sends phone camera image to Claude Vision API
// Returns a short, accessible scene description for the blind user

import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class ClaudeService {
  // ⚠️  Replace with your key from console.anthropic.com
  static const _apiKey = 'YOUR_CLAUDE_API_KEY_HERE';
  static const _url    = 'https://api.anthropic.com/v1/messages';
  static const _model  = 'claude-sonnet-4-20250514';

  // ── Describe a scene from a captured image file ───────────────
  Future<String> describeScene(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    final base64Image = base64Encode(bytes);

    final body = jsonEncode({
      'model': _model,
      'max_tokens': 200,
      'messages': [
        {
          'role': 'user',
          'content': [
            {
              'type': 'image',
              'source': {
                'type': 'base64',
                'media_type': 'image/jpeg',
                'data': base64Image,
              },
            },
            {
              'type': 'text',
              'text': 'You are helping a blind person understand their surroundings. '
                  'Describe what you see in 2–3 short, clear sentences. '
                  'Focus on obstacles, people, signs, doorways, steps, and important objects. '
                  'Be concise and use plain language. Do not mention that this is an image.',
            },
          ],
        }
      ],
    });

    try {
      final response = await http.post(
        Uri.parse(_url),
        headers: {
          'x-api-key':            _apiKey,
          'anthropic-version':    '2023-06-01',
          'content-type':         'application/json',
        },
        body: body,
      );

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        return json['content'][0]['text'] as String;
      } else {
        return 'Could not describe the scene. Please try again.';
      }
    } catch (e) {
      return 'No internet connection. Scene description unavailable.';
    }
  }
}
