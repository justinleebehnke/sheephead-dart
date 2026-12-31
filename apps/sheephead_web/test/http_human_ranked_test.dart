@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_web/src/game_client.interface.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/http_account.dart';
import 'package:sheephead_web/src/http_human_ranked.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';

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
  late HttpHumanRanked ranked;

  setUp(() async {
    mailbox = _Mailbox();
    server = await startServer(
      mailer: mailbox,
      rankedGrace: const Duration(milliseconds: 200),
    );
    ranked = HttpHumanRanked(server.baseUri);
  });
  tearDown(() => server.close());

  Future<String> signIn(String email) async {
    final account = HttpAccount(server.baseUri);
    await account.requestLink(email);
    return (await account.verify(mailbox.code!)).session!;
  }

  test('opening a match seats the player at its table', () async {
    // Given
    final session = await signIn('ann@example.com');

    // When
    final ticket = await ranked.open(session, seats: 5);

    // Then
    expect(ticket!.seat, 0);
    expect(ticket.code, isNotEmpty);
  });

  test('a friend joins by the code, in the next seat', () async {
    // Given
    final opened = (await ranked.open(
      await signIn('ann@example.com'),
      seats: 4,
    ))!;

    // When
    final ticket = await ranked.join(
      await signIn('ben@example.com'),
      opened.code,
    );

    // Then
    expect((ticket!.code, ticket.seat), (opened.code, 1));
  });

  test('without signing in there is no seat', () async {
    // Then
    expect(await ranked.open('nobody', seats: 4), isNull);
    expect(await ranked.join('nobody', 'ABCD'), isNull);
  });

  test('a player\'s unfinished match is their current one', () async {
    // Given
    final session = await signIn('ann@example.com');
    final opened = (await ranked.open(session, seats: 4))!;

    // Then
    expect(await ranked.current(session), opened.code);
  });

  test('with no match there is no current one', () async {
    // Then
    expect(await ranked.current(await signIn('ann@example.com')), isNull);
  });

  test('before any match there is nobody in the standings', () async {
    // Then
    expect(await ranked.standings(await signIn('ann@example.com')), isEmpty);
  });

  test('signed out there are no standings', () async {
    // Then
    expect(await ranked.standings('nobody'), isNull);
  });

  test(
    'when a player leaves mid-hand, the others are told the match has ended',
    () async {
      // Given: four players at the table
      final first = (await ranked.open(
        await signIn('ann@example.com'),
        seats: 4,
      ))!;
      final tickets = [first];
      for (final name in ['ben', 'cat', 'dan']) {
        tickets.add(
          (await ranked.join(await signIn('$name@example.com'), first.code))!,
        );
      }
      final clients = <IGameClient>[];
      for (final ticket in tickets) {
        final seats = _Seats()..remember(ticket.code, ticket.token);
        clients.add(
          await GameFactory(
            server.baseUri,
            seats,
          ).lobby().sitDown(ticket.code, 'You'),
        );
      }
      final mover = clients.firstWhere((c) => c.view.isMyTurnToAct);
      await mover.submit(PassCommandDto(mover.view.id));
      final stayed = clients.firstWhere((c) => c != mover);
      final told = stayed.status.firstWhere((s) => s != null);

      // When: the player who just moved leaves mid-hand
      mover.close();

      // Then
      expect(await told, contains('match has ended'));
      for (final c in clients) {
        c.close();
      }
    },
  );
}
