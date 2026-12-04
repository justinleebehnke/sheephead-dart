import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeClock implements IClock {
  DateTime at = DateTime.utc(2026, 12, 4, 10);
  @override
  DateTime now() => at;
}

class _FakeTokens implements ITokenSource {
  var _n = 0;
  @override
  String token() => 't${_n++}';
  @override
  String tableCode() => 'ABCD';
}

class _FakeMailer implements ISignInMailer {
  final sent = <(String, String)>[];
  var works = true;
  @override
  Future<bool> sendSignInLink(String email, String code) async {
    sent.add((email, code));
    return works;
  }
}

void main() {
  late _FakeClock clock;
  late _FakeMailer mailer;
  late MemoryRecordStore store;
  late SignInDesk desk;

  setUp(() {
    clock = _FakeClock();
    mailer = _FakeMailer();
    store = MemoryRecordStore();
    desk = SignInDesk(store, _FakeTokens(), clock, mailer);
  });

  test('asking for a link mails a code to that email', () async {
    // When
    final taken = await desk.request('ann@example.com');

    // Then
    expect(taken, isTrue);
    expect(mailer.sent, [('ann@example.com', 't0')]);
  });

  test('an email is the same account whatever its case or spaces', () async {
    // When
    await desk.request('  Ann@Example.COM ');

    // Then
    expect(mailer.sent.single.$1, 'ann@example.com');
  });

  test('something that is not an email gets no link', () async {
    // Then
    expect(await desk.request('not an email'), isFalse);
    expect(await desk.request(42), isFalse);
    expect(mailer.sent, isEmpty);
  });

  test('following the link opens a session for that email', () async {
    // Given
    await desk.request('ann@example.com');

    // When
    final session = desk.verify('t0');

    // Then
    expect(session, 't1');
    expect(desk.emailFor('t1'), 'ann@example.com');
  });

  test('a link works only once', () async {
    // Given
    await desk.request('ann@example.com');
    desk.verify('t0');

    // Then
    expect(desk.verify('t0'), isNull);
  });

  test('a link still works at 15 minutes, and not after', () async {
    // Given
    await desk.request('ann@example.com');
    await desk.request('bo@example.com');

    // When
    clock.at = clock.at.add(const Duration(minutes: 15));
    final onTime = desk.verify('t0');
    clock.at = clock.at.add(const Duration(seconds: 1));
    final late = desk.verify('t1');

    // Then
    expect(onTime, isNotNull);
    expect(late, isNull);
  });

  test('made-up codes and sessions are nobody', () {
    // Then
    expect(desk.verify('nope'), isNull);
    expect(desk.emailFor('nope'), isNull);
  });

  test(
    'a made-up session is nobody, even while someone is signed in',
    () async {
      // Given
      await desk.request('ann@example.com');
      desk.verify('t0');

      // Then
      expect(desk.emailFor('nope'), isNull);
    },
  );

  test('sessions outlive the desk, since they are kept in its store', () async {
    // Given
    await desk.request('ann@example.com');
    final session = desk.verify('t0')!;

    // When
    final restarted = SignInDesk(store, _FakeTokens(), clock, mailer);

    // Then
    expect(restarted.emailFor(session), 'ann@example.com');
  });

  test('a used link stays used after a restart', () async {
    // Given
    await desk.request('ann@example.com');
    desk.verify('t0');

    // When
    final restarted = SignInDesk(store, _FakeTokens(), clock, mailer);

    // Then
    expect(restarted.verify('t0'), isNull);
  });

  test('when the mail cannot be sent, the player is told so', () async {
    // Given
    mailer.works = false;

    // Then
    expect(await desk.request('ann@example.com'), isFalse);
  });
}
