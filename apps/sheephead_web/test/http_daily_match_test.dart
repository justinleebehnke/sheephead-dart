@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/http_account.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';
import 'package:sheephead_web/src/http_daily_match.dart';

class _Seats implements ISeatStore {
  final tokens = <String, String>{};
  @override
  String? tokenFor(String code) => tokens[code];
  @override
  void remember(String code, String token) => tokens[code] = token;
}

class _Mailbox implements ISignInMailer {
  String? code;
  @override
  Future<bool> sendSignInLink(String email, String code) async {
    this.code = code;
    return true;
  }
}

/// Today in US Central time, and whether this is the one hour a night
/// when five and six hours behind UTC disagree.
String _behind(int hours) => DateTime.now()
    .toUtc()
    .subtract(Duration(hours: hours))
    .toIso8601String()
    .substring(0, 10);
final _today = _behind(6);
final _ambiguous = _behind(5) != _behind(6);

class _Clock implements IClock {
  DateTime time = DateTime.parse('2026-12-07T18:00:00Z');
  @override
  DateTime now() => time;
}

void main() {
  late IRunningServer server;
  late _Mailbox mailbox;
  late HttpDailyMatch daily;

  setUp(() async {
    mailbox = _Mailbox();
    server = await startServer(adminToken: 'admin', mailer: mailbox);
    daily = HttpDailyMatch(server.baseUri);
  });
  tearDown(() => server.close());

  Future<String> signIn() async {
    final account = HttpAccount(server.baseUri);
    await account.requestLink('ann@example.com');
    return (await account.verify(mailbox.code!)).session!;
  }

  Future<void> upload({
    int firstSeed = 100,
    int firstSeat = 0,
    int hands = 4,
  }) async {
    await http.post(
      server.baseUri.resolve('/daily?token=admin'),
      body: jsonEncode({
        'date': _today,
        'aiVersion': 'v9',
        'hands': [
          {
            'seed': firstSeed,
            'seat': firstSeat,
            'best': 9,
            'ai': 0,
            'novice': 0,
          },
          for (var seat = 1; seat < hands; seat++)
            {'seed': 100 + seat, 'seat': seat, 'best': 9, 'ai': 0, 'novice': 0},
        ],
      }),
    );
  }

  group('today\'s match', skip: _ambiguous, () {
    test('with none uploaded, there is no match today', () async {
      // Then
      expect(await daily.today(), isNull);
    });

    test('the app learns how many hands today\'s match has', () async {
      // Given
      await upload();

      // Then
      expect((await daily.today())!.hands, 4);
    });

    test('a signed-in player gets a seat at their first hand, and no scores '
        'yet', () async {
      // Given
      await upload();
      final session = await signIn();

      // When
      final ticket = await daily.play(session);

      // Then
      expect(ticket!.hand, 1);
      expect(ticket.seat, 0);
      expect(ticket.code, isNotEmpty);
      expect(ticket.token, isNotEmpty);
      expect((await daily.results(session))!.hands, isEmpty);
    });

    test('the app sits down in the seat the server gave the player, with '
        'helps off', () async {
      // Given
      await upload();
      final ticket = (await daily.play(await signIn()))!;

      // When
      final controller = await GameFactory(
        server.baseUri,
        _Seats(),
      ).daily(ticket);
      addTearDown(controller.dispose);

      // Then
      expect(controller.view.id.value, ticket.seat);
      expect(controller.areHelpsAllowed, isFalse);
    });

    test(
      'a finished hand comes back beside the day\'s best, AI and novice',
      () async {
        // Given
        await upload();
        final session = await signIn();
        final ticket = (await daily.play(session))!;
        final seats = _Seats()..remember(ticket.code, ticket.token);
        final client = await GameFactory(
          server.baseUri,
          seats,
        ).lobby().sitDown(ticket.code, 'You');
        addTearDown(client.close);

        // When
        await client.setAutopilot(on: true);
        var results = await daily.results(session);
        for (var i = 0; i < 100 && results!.hands.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          results = await daily.results(session);
        }

        // Then
        final hand = results!.hands.single;
        expect([hand.best, hand.ai, hand.novice], [9, 0, 0.0]);
        expect([hand.seed, hand.seat], [100 + ticket.seat, ticket.seat]);
        expect(results.place, isNull);
      },
    );

    test('a costly choice comes back as the moves the player and the AI '
        'made, with both scores and the AI\'s reasons', () async {
      // Given: seed 104 from seat 1, a hand the AI passes and picking costs
      await upload(firstSeed: 104, firstSeat: 1);
      final session = await signIn();
      final ticket = (await daily.play(session))!;
      final seats = _Seats()..remember(ticket.code, ticket.token);
      final client = await GameFactory(
        server.baseUri,
        seats,
      ).lobby().sitDown(ticket.code, 'You');
      addTearDown(client.close);

      // When
      await client.submit(const PickCommandDto(PlayerId(1)));
      await client.setAutopilot(on: true);
      var results = await daily.results(session);
      for (var i = 0; i < 100 && results!.hands.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        results = await daily.results(session);
      }

      // Then
      final moment = results!.hands.single.moments.single;
      expect(moment.played, isA<PickCommandDto>());
      expect(moment.aiChoice, isA<PassCommandDto>());
      expect([moment.points, moment.inHindsight], [-14, -1]);
      expect(moment.summary, 'Pass');
      expect(moment.reasons, isNotEmpty);
    });

    test('finishing the day comes back as a streak and a place', () async {
      // Given: a one-hand day
      await upload(hands: 1);
      final session = await signIn();
      final ticket = (await daily.play(session))!;
      final seats = _Seats()..remember(ticket.code, ticket.token);
      final client = await GameFactory(
        server.baseUri,
        seats,
      ).lobby().sitDown(ticket.code, 'You');
      addTearDown(client.close);

      // When
      await client.setAutopilot(on: true);
      var results = await daily.results(session);
      for (var i = 0; i < 100 && results!.hands.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        results = await daily.results(session);
      }

      // Then
      expect(results!.streak, 1);
      expect([results.place, results.of], [1, 1]);
      final board = (await daily.leaderboard(session))!;
      expect(
        [for (final r in board) (r.place, r.name, r.total, r.isMe)],
        [(1, 'A player', results.hands.single.points, true)],
      );
      expect(board.single.hands, [results.hands.single.points]);
    });

    test('the leaderboard is nothing before the day is finished', () async {
      // Given
      await upload();
      final session = await signIn();

      // Then
      expect(await daily.leaderboard(session), isNull);
    });

    test('a player who has finished no day has an empty history', () async {
      // Given
      await upload();
      final session = await signIn();

      // When
      final history = (await daily.history(session))!;

      // Then
      expect(history.days, isEmpty);
      expect(history.daysPlayed, 0);
    });

    test('a finished day comes back in the history against the AI', () async {
      // Given: a one-hand day the AI scores 0 on
      await upload(hands: 1);
      final session = await signIn();
      final ticket = (await daily.play(session))!;
      final seats = _Seats()..remember(ticket.code, ticket.token);
      final client = await GameFactory(
        server.baseUri,
        seats,
      ).lobby().sitDown(ticket.code, 'You');
      addTearDown(client.close);
      await client.setAutopilot(on: true);
      var results = await daily.results(session);
      for (var i = 0; i < 100 && results!.hands.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        results = await daily.results(session);
      }
      final points = results!.hands.single.points;

      // When
      final history = (await daily.history(session))!;

      // Then
      final day = history.days.single;
      expect(
        (day.date, day.points, day.ai, day.vsAi),
        (_today, points, 0, points),
      );
      expect(
        (
          history.daysPlayed,
          history.avgVsAi,
          history.streak,
          history.bestStreak,
        ),
        (1, points.toDouble(), 1, 1),
      );
    });

    test('with no one placed, the standings are empty', () async {
      // Given
      await upload();
      final session = await signIn();

      // When
      final week = await daily.standings(session, allTime: false);
      final allTime = await daily.standings(session, allTime: true);

      // Then
      expect(week, isEmpty);
      expect(allTime, isEmpty);
    });

    test('the server\'s refusals come back as nothing', () async {
      // Given
      await upload();

      // Then
      expect(await daily.play('made-up'), isNull);
      expect(await daily.results('made-up'), isNull);
      expect(await daily.history('made-up'), isNull);
      expect(await daily.standings('made-up', allTime: false), isNull);
    });
  });

  test('with the server unreachable, nothing breaks', () async {
    // Given
    final away = HttpDailyMatch(Uri.parse('http://127.0.0.1:1'));

    // Then
    expect(await away.today(), isNull);
    expect(await away.play('s'), isNull);
    expect(await away.results('s'), isNull);
    expect(await away.leaderboard('s'), isNull);
  });

  test(
    'a player who finished three days this week is placed, by name',
    () async {
      // Given: a server whose day the test sets, and three one-hand days
      final clock = _Clock();
      final mail = _Mailbox();
      final own = await startServer(
        adminToken: 'admin',
        mailer: mail,
        clock: clock,
      );
      addTearDown(own.close);
      final account = HttpAccount(own.baseUri);
      await account.requestLink('ann@example.com');
      final session = (await account.verify(mail.code!)).session!;
      final ownDaily = HttpDailyMatch(own.baseUri);
      for (final date in ['2026-12-07', '2026-12-08', '2026-12-09']) {
        clock.time = DateTime.parse('${date}T18:00:00Z');
        await http.post(
          own.baseUri.resolve('/daily?token=admin'),
          body: jsonEncode({
            'date': date,
            'aiVersion': 'v16',
            'hands': [
              {'seed': 100, 'seat': 0, 'best': 9, 'ai': 0, 'novice': 0},
            ],
          }),
        );
        final ticket = (await ownDaily.play(session))!;
        final seats = _Seats()..remember(ticket.code, ticket.token);
        final client = await GameFactory(
          own.baseUri,
          seats,
        ).lobby().sitDown(ticket.code, 'You');
        await client.setAutopilot(on: true);
        var results = await ownDaily.results(session);
        for (var i = 0; i < 100 && results!.hands.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          results = await ownDaily.results(session);
        }
        client.close();
      }

      // When
      final rows = (await ownDaily.standings(session, allTime: false))!;

      // Then
      final row = rows.single;
      expect(
        (row.place, row.name, row.days, row.isMe),
        (1, 'A player', 3, true),
      );
    },
  );
}
