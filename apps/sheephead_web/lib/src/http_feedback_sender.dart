import 'dart:convert';

import 'package:http/http.dart' as http;

import 'feedback_sender.interface.dart';

/// Posts feedback to the server's `/feedback`.
class HttpFeedbackSender implements IFeedbackSender {
  const HttpFeedbackSender(this._server);

  final Uri _server;

  @override
  Future<String?> send(Map<String, Object?> report) async {
    try {
      final response = await http
          .post(
            _server.resolve('/feedback'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode(report),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body);
      return json is Map && json['id'] is String ? json['id'] as String : null;
    } on Object {
      return null;
    }
  }
}
