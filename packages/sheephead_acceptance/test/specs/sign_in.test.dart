import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final mailbox = Mailbox();
  final game = useServer(mailer: mailbox);

  test('a player asks for a sign-in link, follows it, and is signed in as '
      'their email', () async {
    // Given
    await game().requestSignIn('ann@example.com');
    final code = mailbox.lastLinkFor('ann@example.com')!;

    // When
    final session = await game().followSignInLink(code);

    // Then
    expect(await game().whoAmI(session!), 'ann@example.com');
  });

  test('a sign-in link works only once', () async {
    // Given
    await game().requestSignIn('bo@example.com');
    final code = mailbox.lastLinkFor('bo@example.com')!;
    await game().followSignInLink(code);

    // When
    final again = await game().followSignInLink(code);

    // Then
    expect(again, isNull);
  });

  test('a made-up link signs nobody in', () async {
    // Then
    expect(await game().followSignInLink('not-a-real-code'), isNull);
  });

  test('something that is not an email gets no link', () async {
    // When
    final taken = await game().requestSignIn('not an email');

    // Then
    expect(taken, isFalse);
    expect(mailbox.lastLinkFor('not an email'), isNull);
  });

  test('a made-up session is nobody', () async {
    // Then
    expect(await game().whoAmI('not-a-session'), isNull);
  });
}
