@TestOn('vm')
library;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_web/src/http_feedback_sender.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late IRunningServer server;

  setUp(() async => server = await startServer(adminToken: 'secret'));
  tearDown(() => server.close());

  test('a report sent from the app reaches the server', () async {
    // Given
    final sender = HttpFeedbackSender(server.baseUri);

    // When
    final id = await sender.send({'comment': 'The cards are small'});

    // Then
    expect(id, isNotNull);
    final read = await http.get(
      server.baseUri.resolve('/feedback?token=secret'),
    );
    final reports = (jsonDecode(read.body) as Map)['reports'] as List;
    expect((reports.single as Map)['comment'], 'The cards are small');
  });

  test('with the server unreachable, nothing is sent and nothing breaks', () {
    // Given
    final sender = HttpFeedbackSender(Uri.parse('http://127.0.0.1:1'));

    // Then
    expect(sender.send({'comment': 'hi'}), completion(isNull));
  });
}
