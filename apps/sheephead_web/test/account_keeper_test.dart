import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/account.interface.dart';
import 'package:sheephead_web/src/account_keeper.dart';
import 'package:sheephead_web/src/opened_session.dto.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';
import 'package:sheephead_web/src/sign_in_outcome.dart';
import 'package:sheephead_web/src/who_am_i.dto.dart';

class _FakeAccount implements IAccount {
  final linksFor = <String>[];
  var isReachable = true;
  String? name;

  @override
  Future<bool> requestLink(String email) async {
    linksFor.add(email);
    return email.contains('@');
  }

  @override
  Future<OpenedSessionDto> verify(String code) async => OpenedSessionDto(
    isReached: isReachable,
    session: isReachable && code == 'good' ? 's1' : null,
  );

  @override
  Future<WhoAmIDto> whoAmI(String session) async => WhoAmIDto(
    isReached: isReachable,
    email: isReachable && session == 's1' ? 'ann@example.com' : null,
    name: name,
  );

  @override
  Future<bool> chooseName(String session, String name) async {
    if (session != 's1' || name.trim().length < 2) return false;
    this.name = name.trim();
    return true;
  }
}

class _FakeStore implements ISettingsStore {
  _FakeStore([this.saved]);
  String? saved;
  @override
  String? load() => saved;
  @override
  void save(String json) => saved = json;
}

const _good = 'https://sheephead.club/?signIn=good';

/// Answers whose session it is only when told to.
class _SlowAccount extends _FakeAccount {
  final answer = Completer<WhoAmIDto>();

  @override
  Future<WhoAmIDto> whoAmI(String session) =>
      session == 'old' ? answer.future : super.whoAmI(session);
}

void main() {
  test('a link is found in whatever was copied around it, or wrapped by an '
      'email scanner', () async {
    for (final pasted in [
      ' $_good\n',
      'Follow this link to sign in to Sheephead:\n\n$_good\n\nIt works once',
      'https://scan.example/?url=https%3A%2F%2Fsheephead.club%2F%3FsignIn%3Dgood&x=1',
    ]) {
      // When
      final outcome = await AccountKeeper(
        _FakeAccount(),
        _FakeStore(),
      ).follow(pasted);

      // Then
      expect(outcome, SignInOutcome.signedIn, reason: pasted);
    }
  });

  test('text with no sign-in link in it is not one', () async {
    // When
    final outcome = await AccountKeeper(
      _FakeAccount(),
      _FakeStore(),
    ).follow('https://sheephead.club/?t=ABCD');

    // Then
    expect(outcome, SignInOutcome.notALink);
  });

  test('a link followed while the server cannot be reached may be tried '
      'again', () async {
    // Given
    final account = _FakeAccount()..isReachable = false;
    final keeper = AccountKeeper(account, _FakeStore());
    final first = await keeper.follow(_good);

    // When
    account.isReachable = true;
    final second = await keeper.follow(_good);

    // Then
    expect(first, SignInOutcome.unreachable);
    expect(second, SignInOutcome.signedIn);
  });

  test(
    'a late answer about an older session does not undo a sign-in',
    () async {
      // Given
      final account = _SlowAccount();
      final store = _FakeStore('old');
      final keeper = AccountKeeper(account, store);
      final starting = keeper.start();
      await keeper.follow(_good);

      // When
      account.answer.complete(const WhoAmIDto(isReached: true));
      await starting;

      // Then
      expect(keeper.email.value, 'ann@example.com');
      expect(store.saved, 's1');
    },
  );

  test('with nothing kept and no link, nobody is signed in', () async {
    // Given
    final keeper = AccountKeeper(_FakeAccount(), _FakeStore());

    // When
    await keeper.start();

    // Then
    expect(keeper.email.value, isNull);
  });

  test(
    'following a sign-in link signs the player in and keeps the session',
    () async {
      // Given
      final store = _FakeStore();
      final keeper = AccountKeeper(_FakeAccount(), store);

      // When
      final outcome = await keeper.follow(_good);

      // Then
      expect(outcome, SignInOutcome.signedIn);
      expect(keeper.email.value, 'ann@example.com');
      expect(store.saved, 's1');
    },
  );

  test('signing in learns the name the player chose, if any', () async {
    // Given
    final keeper = AccountKeeper(
      _FakeAccount()..name = 'Ann',
      _FakeStore('s1'),
    );

    // When
    await keeper.start();

    // Then
    expect(keeper.name.value, 'Ann');
  });

  test('choosing a name sends it and shows it; a refused one changes '
      'nothing', () async {
    // Given
    final keeper = AccountKeeper(_FakeAccount(), _FakeStore('s1'));
    await keeper.start();

    // When
    final taken = await keeper.chooseName('Grandma Ann');
    final refused = await keeper.chooseName('A');

    // Then
    expect([taken, refused], [true, false]);
    expect(keeper.name.value, 'Grandma Ann');
  });

  test('signing out forgets the name', () async {
    // Given
    final keeper = AccountKeeper(
      _FakeAccount()..name = 'Ann',
      _FakeStore('s1'),
    );
    await keeper.start();

    // When
    keeper.signOut();

    // Then
    expect(keeper.name.value, isNull);
  });

  test('a kept session signs the player in on their next visit', () async {
    // Given
    final keeper = AccountKeeper(_FakeAccount(), _FakeStore('s1'));

    // When
    await keeper.start();

    // Then
    expect(keeper.email.value, 'ann@example.com');
  });

  test(
    'a used or expired link says so, and leaves a kept session alone',
    () async {
      // Given
      final store = _FakeStore('s1');
      final keeper = AccountKeeper(_FakeAccount(), store);

      // When
      await keeper.start();
      final outcome = await keeper.follow(
        'https://sheephead.club/?signIn=stale',
      );

      // Then
      expect(outcome, SignInOutcome.refused);
      expect(keeper.email.value, 'ann@example.com');
    },
  );

  test('a kept session the server no longer knows is forgotten', () async {
    // Given
    final store = _FakeStore('old');
    final keeper = AccountKeeper(_FakeAccount(), store);

    // When
    await keeper.start();

    // Then
    expect(keeper.email.value, isNull);
    expect(store.saved, '');
  });

  test('asking for a link passes the email on, trimmed', () async {
    // Given
    final account = _FakeAccount();
    final keeper = AccountKeeper(account, _FakeStore());

    // When
    final sent = await keeper.requestLink(' ann@example.com ');

    // Then
    expect(sent, isTrue);
    expect(account.linksFor, ['ann@example.com']);
  });

  test('signing out forgets the session', () async {
    // Given
    final store = _FakeStore();
    final keeper = AccountKeeper(_FakeAccount(), store);
    await keeper.follow(_good);

    // When
    keeper.signOut();

    // Then
    expect(keeper.email.value, isNull);
    expect(store.saved, '');
  });

  test('when the server cannot be reached, the kept session is kept for '
      'next time', () async {
    // Given
    final store = _FakeStore('s1');
    final keeper = AccountKeeper(_FakeAccount()..isReachable = false, store);

    // When
    await keeper.start();

    // Then
    expect(keeper.email.value, isNull);
    expect(store.saved, 's1');
  });

  test(
    'a signed-in player\'s session is at hand; nobody else has one',
    () async {
      // Given
      final keeper = AccountKeeper(_FakeAccount(), _FakeStore());
      final before = keeper.session;

      // When
      await keeper.follow(_good);

      // Then
      expect(before, isNull);
      expect(keeper.session, 's1');
    },
  );
}
