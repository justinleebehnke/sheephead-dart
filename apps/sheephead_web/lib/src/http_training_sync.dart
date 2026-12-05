import 'dart:convert';

import 'package:http/http.dart' as http;

import 'training_sync.interface.dart';

/// Keeps training progress through the server's `/me/training`.
class HttpTrainingSync implements ITrainingSync {
  const HttpTrainingSync(this._server);

  final Uri _server;
  static const _wait = Duration(seconds: 20);

  @override
  Future<Map<String, Object?>?> pull(String session) async {
    try {
      final url = _server
          .resolve('/me/training')
          .replace(queryParameters: {'session': session});
      final response = await http.get(url).timeout(_wait);
      if (response.statusCode != 200) return null;
      return switch (jsonDecode(response.body)) {
        {'progress': final Map<String, Object?> progress} => progress,
        {'progress': null} => {},
        _ => null,
      };
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> push(String session, Map<String, Object?> progress) async {
    try {
      final response = await http
          .post(
            _server.resolve('/me/training'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({'session': session, 'progress': progress}),
          )
          .timeout(_wait);
      return response.statusCode == 200;
    } on Object {
      return false;
    }
  }
}
