import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/account.interface.dart';
import 'package:sheephead_web/src/account_keeper.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';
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
  Future<String?> verify(String code) async => code == 'good' ? 's1' : null;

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

void main() {
  test('with nothing kept and no link, nobody is signed in', () async {
    // Given
    final keeper = AccountKeeper(_FakeAccount(), _FakeStore());

    // When
    await keeper.start(null);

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
      final signedIn = await keeper.start('good');

      // Then
      expect(signedIn, isTrue);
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
    await keeper.start(null);

    // Then
    expect(keeper.name.value, 'Ann');
  });

  test('choosing a name sends it and shows it; a refused one changes '
      'nothing', () async {
    // Given
    final keeper = AccountKeeper(_FakeAccount(), _FakeStore('s1'));
    await keeper.start(null);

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
    await keeper.start(null);

    // When
    keeper.signOut();

    // Then
    expect(keeper.name.value, isNull);
  });

  test('a kept session signs the player in on their next visit', () async {
    // Given
    final keeper = AccountKeeper(_FakeAccount(), _FakeStore('s1'));

    // When
    await keeper.start(null);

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
      final signedIn = await keeper.start('stale');

      // Then
      expect(signedIn, isFalse);
      expect(keeper.email.value, 'ann@example.com');
    },
  );

  test('a kept session the server no longer knows is forgotten', () async {
    // Given
    final store = _FakeStore('old');
    final keeper = AccountKeeper(_FakeAccount(), store);

    // When
    await keeper.start(null);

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
    await keeper.start('good');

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
    await keeper.start(null);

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
      await keeper.start('good');

      // Then
      expect(before, isNull);
      expect(keeper.session, 's1');
    },
  );
}
