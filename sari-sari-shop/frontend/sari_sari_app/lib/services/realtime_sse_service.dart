/*
import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

class RealtimeSseEvent {
  final String type;
  final Map<String, dynamic> payload;
  final DateTime receivedAt;

  RealtimeSseEvent({
    required this.type,
    required this.payload,
    DateTime? receivedAt,
  }) : receivedAt = receivedAt ?? DateTime.now();
}

/// Minimal SSE client for dashboard refresh.
///
/// Protocol:
/// - Backend sends: `event: <type>\ndata: <json>\n\n`
class RealtimeSseService {
  RealtimeSseService({
    this.baseUrl = 'http://localhost:3000',
  });

  final String baseUrl;

  Stream<RealtimeSseEvent> connect({
    required String storeId,
  }) {
    final controller = StreamController<RealtimeSseEvent>.broadcast();

    () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString('auth_token');

        final uri =
            Uri.parse('$baseUrl/api/realtime/subscribe?store_id=$storeId');

        final request = http.Request('GET', uri);
        if (token != null && token.isNotEmpty) {
          request.headers['Authorization'] = 'Bearer $token';
        }
        request.headers['Accept'] = 'text/event-stream';

        final response = await request.send();
        if (response.statusCode != 200) {
          throw Exception('SSE connect failed: ${response.statusCode}');
        }

        final buffer = StringBuffer();
        String? currentEvent;

        response.stream.transform(utf8.decoder).listen((chunk) {
          buffer.write(chunk);

          final data = buffer.toString();
          // Process complete SSE message blocks separated by double newline.
          while (true) {
            final sepIndex = data.indexOf('\n\n');
            if (sepIndex == -1) break;

            final rawMessage = data.substring(0, sepIndex);
            final rest = data.substring(sepIndex + 2);

            buffer
              ..clear()
              ..write(rest);

            currentEvent = null;
            String? jsonData;

            for (final line in rawMessage.split('\n')) {
              if (line.startsWith('event:')) {
                currentEvent = line.substring('event:'.length).trim();
              } else if (line.startsWith('data:')) {
                jsonData = (jsonData == null ? '' : '$jsonData') +
                    line.substring('data:'.length).trim();
              }
            }

            if (currentEvent != null &&
                jsonData != null &&
                jsonData!.isNotEmpty) {
              final decoded = jsonDecode(jsonData!);
              if (decoded is Map<String, dynamic>) {
                controller.add(
                  RealtimeSseEvent(
                    type: currentEvent!,
                    payload: decoded,
                  ),
                );
              }
            }

            // Continue processing remaining messages.
          }
        }, onError: (e, st) {
          controller.addError(e, st);
        }, onDone: () {
          controller.close();
        });
      } catch (e, st) {
        controller.addError(e, st);
        controller.close();
      }
    }();

    return controller.stream;
  }
}
*/
