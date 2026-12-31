@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/http_account.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';
import 'package:sheephead_web/src/http_ranked_match.dart';

class _Mailbox implements ISignInMailer {
  String? code;
  @override
  Future<bool> sendSignInLink(String email, String code) async {
    this.code = code;
    return true;
  }
}

class _Seats implements ISeatStore {
  final tokens = <String, String>{};
  @override
  String? tokenFor(String code) => tokens[code];
  @override
  void remember(String code, String token) => tokens[code] = token;
}

void main() {
  late IRunningServer server;
  late _Mailbox mailbox;
  late HttpRankedMatch ranked;

  setUp(() async {
    mailbox = _Mailbox();
    server = await startServer(mailer: mailbox);
    ranked = HttpRankedMatch(server.baseUri);
  });
  tearDown(() => server.close());

  Future<String> signIn() async {
    final account = HttpAccount(server.baseUri);
    await account.requestLink('ann@example.com');
    return (await account.verify(mailbox.code!)).session!;
  }

  test('a new match has 20 hands and none played', () async {
    // Given
    final session = await signIn();

    // When
    final match = (await ranked.match(session))!;

    // Then
    expect(match.length, 20);
    expect(match.hands, isEmpty);
  });

  test('playing gets a seat at the first hand', () async {
    // Given
    final session = await signIn();

    // When
    final ticket = (await ranked.play(session))!;

    // Then
    expect((ticket.hand, ticket.seat), (1, 0));
    expect(ticket.code, isNotEmpty);
  });

  test('the server\'s refusals come back as nothing', () async {
    // Then
    expect(await ranked.play('made-up'), isNull);
    expect(await ranked.match('made-up'), isNull);
  });

  test('with the server unreachable, nothing breaks', () async {
    // Given
    final away = HttpRankedMatch(Uri.parse('http://127.0.0.1:1'));

    // Then
    expect(await away.play('s'), isNull);
    expect(await away.match('s'), isNull);
  });

  test('a hand handed to the computer comes back as left: as the AI would '
      'play it, less 3', () async {
    // Given
    final session = await signIn();
    final ticket = (await ranked.play(session))!;
    final client = await GameFactory(
      server.baseUri,
      _Seats()..remember(ticket.code, ticket.token),
    ).lobby().sitDown(ticket.code, 'You');
    addTearDown(client.close);

    // When
    await client.setAutopilot(on: true);
    var match = await ranked.match(session);
    for (var i = 0; i < 100 && match!.hands.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      match = await ranked.match(session);
    }

    // Then
    final hand = match!.hands.single;
    expect((hand.points, hand.vsAi, hand.hasLeft), (hand.ai, -3, true));
    expect(
      (match.rating.hands, match.rating.perHand, match.rating.isProvisional),
      (1, -3.0, true),
    );
  });

  test(
    'a signed-in player gets the standings; with no one placed, none',
    () async {
      // Given
      final session = await signIn();

      // When
      final week = await ranked.standings(session, allTime: false);
      final allTime = await ranked.standings(session, allTime: true);

      // Then
      expect(week, isEmpty);
      expect(allTime, isEmpty);
    },
  );

  test('a player who finishes a match this week is on its standings', () async {
    // Given
    final session = await signIn();
    for (var hand = 1; hand <= 20; hand++) {
      final ticket = (await ranked.play(session))!;
      final client = await GameFactory(
        server.baseUri,
        _Seats()..remember(ticket.code, ticket.token),
      ).lobby().sitDown(ticket.code, 'You');
      await client.setAutopilot(on: true);
      var match = await ranked.match(session);
      for (var i = 0; i < 100 && match!.hands.length < hand; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        match = await ranked.match(session);
      }
      client.close();
    }

    // When
    final week = (await ranked.standings(session, allTime: false))!;

    // Then
    expect(
      [for (final r in week) (r.place, r.name, r.hands, r.perHand, r.isMe)],
      [(1, 'A player', 20, -3.0, true)],
    );
  });

  test('someone not signed in gets no standings', () async {
    // Then
    expect(await ranked.standings('no', allTime: false), isNull);
  });
}
