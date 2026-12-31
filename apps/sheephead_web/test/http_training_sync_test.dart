@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_web/src/http_account.dart';
import 'package:sheephead_web/src/http_training_sync.dart';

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

  Future<String> signIn() async {
    final account = HttpAccount(server.baseUri);
    await account.requestLink('ann@example.com');
    return (await account.verify(mailbox.code!)).session!;
  }

  test('a player with nothing saved gets empty progress', () async {
    // Given
    final session = await signIn();

    // Then
    expect(await HttpTrainingSync(server.baseUri).pull(session), isEmpty);
  });

  test('progress saved to the account comes back', () async {
    // Given
    final session = await signIn();
    final sync = HttpTrainingSync(server.baseUri);

    // When
    final saved = await sync.push(session, {
      'Ann': {
        'unlockAll': false,
        'stars': {'follow': 3},
      },
    });

    // Then
    expect(saved, isTrue);
    expect(await sync.pull(session), {
      'Ann': {
        'unlockAll': false,
        'stars': {'follow': 3},
      },
    });
  });

  test('without a session, nothing is read or saved', () async {
    // Given
    final sync = HttpTrainingSync(server.baseUri);

    // Then
    expect(await sync.pull('made-up'), isNull);
    expect(await sync.push('made-up', {}), isFalse);
  });

  test('with the server unreachable, nothing breaks', () async {
    // Given
    final sync = HttpTrainingSync(Uri.parse('http://127.0.0.1:1'));

    // Then
    expect(await sync.pull('x'), isNull);
    expect(await sync.push('x', {}), isFalse);
  });
}
