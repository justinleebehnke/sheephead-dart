@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/http_hand_reviews.dart';

void main() {
  const codec = HandReviewCodec(ProtocolCodec());
  const hand = HandReviewDto(
    steps: [HandReviewStepDto(hands: [], dealerId: PlayerId(2))],
  );

  Future<HandReviewDto?> ask(void Function(HttpRequest) answer) =>
      HttpOverrides.runZoned(() async {
        final server = await HttpServer.bind('127.0.0.1', 0);
        server.listen(answer);
        final reviews = HttpHandReviews(
          Uri.parse('http://127.0.0.1:${server.port}'),
          codec,
          'ABCD',
          'secret',
        );
        final review = await reviews.review(3);
        await server.close(force: true);
        return review;
      });

  test('it asks for the finished hand with the seat\'s token', () async {
    // Given
    Uri? asked;

    // When
    final review = await ask((request) {
      asked = request.uri;
      request.response
        ..write(jsonEncode(codec.encode(hand)))
        ..close();
    });

    // Then
    expect(asked!.path, '/tables/ABCD/hands/3/review');
    expect(asked!.queryParameters['token'], 'secret');
    expect(review!.steps.single.dealerId, const PlayerId(2));
  });

  test('a hand the server won\'t show is null', () async {
    expect(
      await ask(
        (request) => request.response
          ..statusCode = 404
          ..close(),
      ),
      isNull,
    );
  });
}
