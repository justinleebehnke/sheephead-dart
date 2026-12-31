@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_web/src/http_account.dart';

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

  setUp(() async {
    mailbox = _Mailbox();
    server = await startServer(mailer: mailbox);
  });
  tearDown(() => server.close());

  test('the app asks for a link, follows it, and learns whose session it '
      'is', () async {
    // Given
    final account = HttpAccount(server.baseUri);

    // When
    final sent = await account.requestLink('ann@example.com');
    final session = (await account.verify(mailbox.code!)).session!;
    final who = await account.whoAmI(session);

    // Then
    expect(sent, isTrue);
    expect(who.isReached, isTrue);
    expect(who.email, 'ann@example.com');
  });

  test('a player chooses their name, and learns it back with their '
      'session', () async {
    // Given
    final account = HttpAccount(server.baseUri);
    await account.requestLink('ann@example.com');
    final session = (await account.verify(mailbox.code!)).session!;
    final before = await account.whoAmI(session);

    // When
    final taken = await account.chooseName(session, 'Grandma Ann');
    final refused = await account.chooseName(session, 'A');
    final after = await account.whoAmI(session);

    // Then
    expect(before.name, isNull);
    expect([taken, refused], [true, false]);
    expect(after.name, 'Grandma Ann');
  });

  test('the server\'s refusals come back as no', () async {
    // Given
    final account = HttpAccount(server.baseUri);

    // Then
    expect(await account.requestLink('not an email'), isFalse);
    final opened = await account.verify('made-up');
    expect(opened.isReached, isTrue);
    expect(opened.session, isNull);
    final who = await account.whoAmI('made-up');
    expect([who.isReached, who.email], [true, null]);
  });

  test(
    'with the server unreachable, nothing breaks and nobody is known',
    () async {
      // Given
      final account = HttpAccount(Uri.parse('http://127.0.0.1:1'));

      // Then
      expect(await account.requestLink('ann@example.com'), isFalse);
      expect((await account.verify('x')).isReached, isFalse);
      expect((await account.whoAmI('x')).isReached, isFalse);
    },
  );
}
