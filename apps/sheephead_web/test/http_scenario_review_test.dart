@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_web/src/http_account.dart';
import 'package:sheephead_web/src/http_scenario_review.dart';

class _Mailbox implements ISignInMailer {
  String? code;
  @override
  Future<bool> sendSignInLink(String email, String code) async {
    this.code = code;
    return true;
  }
}

void main() {
  late IRunningServer server;
  late _Mailbox mailbox;
  late HttpScenarioReview review;

  setUp(() async {
    mailbox = _Mailbox();
    server = await startServer(adminToken: 'admin', mailer: mailbox);
    review = HttpScenarioReview(server.baseUri);
  });
  tearDown(() => server.close());

  Future<String> signIn() async {
    final account = HttpAccount(server.baseUri);
    await account.requestLink('ann@example.com');
    return (await account.verify(mailbox.code!)).session!;
  }

  Future<void> upload() => http.post(
    server.baseUri.resolve('/scenarios?token=admin'),
    body: jsonEncode({
      'aiVersion': 'v9.1',
      'scenarios': [
        {
          'seed': 7,
          'seat': 3,
          'decision': 0,
          'aiChoice': {'type': 'pass'},
          'better': {'type': 'pick'},
          'aiPoints': -6,
          'betterPoints': 12,
        },
      ],
    }),
  );

  test('a signed-in player is given a scenario to review, with the AI\'s '
      'choice', () async {
    // Given
    await upload();
    final session = await signIn();

    // When
    final ticket = await review.next(session);

    // Then
    expect((ticket!.seed, ticket.seat, ticket.decision), (7, 3, 0));
    expect(ticket.aiChoice, isA<PassCommandDto>());
    expect((ticket.aiChoice as PassCommandDto).playerId, const PlayerId(3));
  });

  test('answering tells what the AI\'s choice cost, and the scenario is '
      'not given again', () async {
    // Given
    await upload();
    final session = await signIn();
    final ticket = (await review.next(session))!;

    // When
    final outcome = await review.answer(
      session,
      ticket,
      choice: const PickCommandDto(PlayerId(3)),
      opinion: 'wrong',
      note: 'The passes said the blind was rich.',
    );

    // Then
    expect((outcome!.aiPoints, outcome.betterPoints), (-6, 12));
    expect(outcome.better, isA<PickCommandDto>());
    expect(await review.next(session), isNull);
  });

  test('without signing in there is nothing to review', () async {
    // Given
    await upload();

    // Then
    expect(await review.next('nobody'), isNull);
  });

  test(
    'a player\'s answers come back, with each hand to watch again',
    () async {
      // Given
      await upload();
      final session = await signIn();
      final ticket = (await review.next(session))!;
      await review.answer(
        session,
        ticket,
        choice: const PickCommandDto(PlayerId(3)),
        opinion: 'unsure',
        note: 'Not sure.',
      );

      // When
      final mine = (await review.mine(session))!;

      // Then
      final answered = mine.single;
      expect((answered.ticket.seed, answered.ticket.seat), (7, 3));
      expect(answered.ticket.aiChoice, isA<PassCommandDto>());
      expect(answered.choice, isA<PickCommandDto>());
      expect((answered.opinion, answered.note), ('unsure', 'Not sure.'));
    },
  );
}
