import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final mailbox = Mailbox();
  final game = useServer(mailer: mailbox);

  Future<String> signIn(String email) async {
    await game().requestSignIn(email);
    return (await game().followSignInLink(mailbox.lastLinkFor(email)!))!;
  }

  test('a new player has no name yet', () async {
    // Given
    final session = await signIn('ann@example.com');

    // Then
    expect(await game().myName(session), isNull);
  });

  test('a player chooses the name the table knows them by, any name they '
      'like', () async {
    // Given
    final session = await signIn('ann@example.com');

    // When
    final taken = await game().chooseName(session, '  Grandma Ann ');

    // Then
    expect(taken, isTrue);
    expect(await game().myName(session), 'Grandma Ann');
  });

  test('a player can change their name', () async {
    // Given
    final session = await signIn('ann@example.com');
    await game().chooseName(session, 'Ann');

    // When
    await game().chooseName(session, 'Annie');

    // Then
    expect(await game().myName(session), 'Annie');
  });

  test('a name is 2 to 20 characters', () async {
    // Given
    final session = await signIn('ann@example.com');

    // When
    final short = await game().chooseName(session, 'A');
    final long = await game().chooseName(session, 'A' * 21);

    // Then
    expect([short, long], [false, false]);
    expect(await game().myName(session), isNull);
  });

  test('two players may share a name', () async {
    // Given
    final ann = await signIn('ann@example.com');
    final other = await signIn('ann.b@example.com');
    await game().chooseName(ann, 'Ann');

    // When
    final taken = await game().chooseName(other, 'Ann');

    // Then
    expect(taken, isTrue);
  });

  test('nobody can name a made-up session', () async {
    // Then
    expect(await game().chooseName('not-a-session', 'Ann'), isFalse);
  });
}
