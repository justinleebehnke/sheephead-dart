import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/home_screen.dart';
import 'package:sheephead_web/src/home_screen_tip.dart';
import 'package:sheephead_web/src/phone.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';

const _iPhone =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 '
    'Safari/604.1';
const _android =
    'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/140.0.0.0 Mobile Safari/537.36';
const _mac =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/18.5 Safari/605.1.15';

class _NoSeats implements ISeatStore {
  @override
  String? tokenFor(String code) => null;

  @override
  void remember(String code, String token) {}
}

class _FakeStore implements ISettingsStore {
  _FakeStore([this.saved]);
  String? saved;

  @override
  String? load() => saved;

  @override
  void save(String json) => saved = json;
}

/// The first screen on a small phone, with the tip on it.
Future<void> _open(
  WidgetTester tester, {
  Phone phone = Phone.iPhone,
  ISettingsStore? note,
  ISettingsStore? learners,
}) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final stars = learners ?? _FakeStore();
  await tester.pumpWidget(
    MaterialApp(
      home: HomeScreen(
        key: UniqueKey(),
        games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        learners: stars,
        tip: HomeScreenTip(
          phone: phone,
          note: note ?? _FakeStore(),
          learners: stars,
        ),
      ),
    ),
  );
}

/// The app's text font, from Flutter's own copy (tests cannot read the
/// app's .woff2): the test font is far wider, so it would not show what fits.
Future<void> _loadRoboto() async {
  final flutter = Platform.environment['FLUTTER_ROOT'];
  final bytes = File(
    '$flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
  ).readAsBytesSync();
  final font = FontLoader('Roboto')
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await font.load();
}

void main() {
  setUpAll(_loadRoboto);

  group('the phone a browser is on', () {
    test('an iPhone', () {
      expect(phoneOf(_iPhone, touchPoints: 5), Phone.iPhone);
    });

    test('an Android phone', () {
      expect(phoneOf(_android, touchPoints: 5), Phone.android);
    });

    test('an iPad, which calls itself a Mac but can be touched', () {
      expect(phoneOf(_mac, touchPoints: 5), Phone.iPhone);
    });

    test('none for a computer', () {
      expect(phoneOf(_mac, touchPoints: 0), isNull);
    });

    test('none inside another app, which cannot save a shortcut', () {
      expect(phoneOf('$_iPhone Instagram 390.0', touchPoints: 5), isNull);
      expect(phoneOf('$_iPhone [FBAN/FBIOS]', touchPoints: 5), isNull);
      expect(
        phoneOf(_android.replaceFirst('; K', '; K; wv'), touchPoints: 5),
        isNull,
      );
    });
  });

  testWidgets('an iPhone player is told where to find it', (tester) async {
    await _open(tester);

    expect(find.textContaining('Share'), findsOneWidget);
  });

  testWidgets('an Android player is told where to find it', (tester) async {
    await _open(tester, phone: Phone.android);

    expect(find.textContaining('three-dot menu'), findsOneWidget);
  });

  testWidgets('it fits a small phone without scrolling', (tester) async {
    await _open(tester, learners: _FakeStore('{"Ann":{}}'));

    expect(tester.getRect(find.text('Got it')).bottom, lessThan(568));
  });

  testWidgets('"Got it" puts it away for good', (tester) async {
    // Given
    final note = _FakeStore();
    await _open(tester, note: note);

    // When
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Got it'), findsNothing);
    await _open(tester, note: note);
    expect(find.text('Got it'), findsNothing);
  });

  testWidgets('an iPhone player with stars learns they stay behind', (
    tester,
  ) async {
    await _open(tester, learners: _FakeStore('{"Ann":{}}'));

    expect(find.textContaining('stars stay in this browser'), findsOneWidget);
  });

  testWidgets('nobody else is told about stars', (tester) async {
    await _open(tester);
    expect(find.textContaining('stars'), findsNothing);

    await _open(
      tester,
      phone: Phone.android,
      learners: _FakeStore('{"Ann":{}}'),
    );
    expect(find.textContaining('stars'), findsNothing);
  });
}
