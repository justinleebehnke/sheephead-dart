@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_web/src/http_account.dart';
import 'package:sheephead_web/src/http_human_ranked.dart';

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
  late HttpHumanRanked ranked;

  setUp(() async {
    mailbox = _Mailbox();
    server = await startServer(mailer: mailbox);
    ranked = HttpHumanRanked(server.baseUri);
  });
  tearDown(() => server.close());

  Future<String> signIn(String email) async {
    final account = HttpAccount(server.baseUri);
    await account.requestLink(email);
    return (await account.verify(mailbox.code!))!;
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
}
