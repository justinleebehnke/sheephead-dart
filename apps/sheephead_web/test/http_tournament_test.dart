@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/http_account.dart';
import 'package:sheephead_web/src/http_tournament.dart';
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
  late HttpTournament tournament;

  setUp(() async {
    mailbox = _Mailbox();
    server = await startServer(mailer: mailbox, adminToken: 'admin');
    tournament = HttpTournament(server.baseUri);
  });
  tearDown(() => server.close());

  Future<String> signIn() async {
    final account = HttpAccount(server.baseUri);
    await account.requestLink('ann@example.com');
    return (await account.verify(mailbox.code!)).session!;
  }

  Future<void> createOne() async {
    final client = HttpClientForTest(server.baseUri);
    await client.create();
  }

  test('with no tournament there is nothing to show', () async {
    // Given
    final session = await signIn();

    // Then
    expect(await tournament.progress(session), isNull);
  });

  test('a signed-in player sees the open tournament, and is seated at its '
      'first hand', () async {
    // Given
    final session = await signIn();
    await createOne();

    // When
    final progress = (await tournament.progress(session))!;
    final ticket = (await tournament.play(session))!;

    // Then
    expect(
      (progress.name, progress.isOpen, progress.length, progress.played),
      ('January', true, 80, 0),
    );
    expect(progress.endsAt, '2099-01-01T00:00:00.000Z');
    expect((ticket.hand, ticket.seat), (1, 0));
  });

  test('a finished hand counts, and the player is on the standings', () async {
    // Given
    final session = await signIn();
    await createOne();
    final ticket = (await tournament.play(session))!;
    final client = await GameFactory(
      server.baseUri,
      _Seats()..remember(ticket.code, ticket.token),
    ).lobby().sitDown(ticket.code, 'You');
    addTearDown(client.close);

    // When
    await client.setAutopilot(on: true);
    var progress = await tournament.progress(session);
    for (var i = 0; i < 100 && progress!.played == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      progress = await tournament.progress(session);
    }

    // Then
    final rows = (await tournament.standings(session))!;
    expect(
      [
        for (final r in rows)
          if (r.isMe) (r.place, r.name, r.played, r.points),
      ],
      [(3, 'A player', 1, progress!.points)],
    );
    expect([
      for (final r in rows) (r.name, r.played),
    ], containsAll([('Our AI', 80), ('Our strongest AI', 80)]));
  });

  test('someone not signed in gets nothing', () async {
    // Given
    await createOne();

    // Then
    expect(await tournament.progress('no'), isNull);
    expect(await tournament.play('no'), isNull);
    expect(await tournament.standings('no'), isNull);
  });
}

/// The maintainer's side, which the app never does: creates a tournament
/// open now until 2099.
class HttpClientForTest {
  HttpClientForTest(this._server);
  final Uri _server;

  Future<void> create() async {
    final client = HttpClient();
    final request = await client.postUrl(
      _server.resolve('/tournaments?token=admin'),
    );
    request.headers.contentType = ContentType.json;
    request.write(
      '{"id":"jan","name":"January","startsAt":"2020-01-01T00:00:00Z",'
      '"endsAt":"2099-01-01T00:00:00Z"}',
    );
    await (await request.close()).drain<void>();
    client.close();
  }
}
