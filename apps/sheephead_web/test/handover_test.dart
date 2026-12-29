import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/handover.dart';
import 'package:sheephead_web/src/learner_merge.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';

/// What one address keeps, by key.
class _Store implements ISettingsStore {
  const _Store(this._kept, this._key);

  final Map<String, String> _kept;
  final String _key;

  @override
  String? load() => _kept[_key];

  @override
  void save(String json) => _kept[_key] = json;
}

Handover _at(Map<String, String> kept) => Handover(
  Uri.parse('https://sheephead.club'),
  const LearnerMerge(),
  (key) => _Store(kept, key),
);

Uri _leave(Map<String, String> kept, {String link = '/'}) =>
    _at({}).leave(Uri.parse('https://play.sheephead.club').resolve(link), kept);

void main() {
  test('a visitor with nothing kept is sent to the new address', () {
    // When
    final to = _leave({});

    // Then
    expect((to.scheme, to.host, to.path), ('https', 'sheephead.club', '/'));
  });

  test('an old invite or sign-in link still leads to its place', () {
    // When
    final to = _leave({}, link: '/?t=ABCD&signIn=x1');

    // Then
    expect(to.queryParameters, {'t': 'ABCD', 'signIn': 'x1'});
  });

  test('what was kept never goes to a web server', () {
    // When
    final to = _leave({'sheephead.session': 'secret'}, link: '/?t=ABCD');

    // Then
    expect(to.query, 't=ABCD');
  });

  test('settings, seats and the sign-in arrive at the new address', () {
    // Given
    final old = {
      'sheephead.pace': '{"card":2}',
      'sheephead.seat.ABCD': 'token',
      'sheephead.session': 'mine',
      'sheephead.learners': '{"Zoë":{"unlockAll":true,"stars":{"trick":3}}}',
    };
    final arrived = <String, String>{};

    // When
    _at(arrived).arrive(_leave(old));

    // Then
    expect(arrived, containsPair('sheephead.pace', '{"card":2}'));
    expect(arrived, containsPair('sheephead.seat.ABCD', 'token'));
    expect(arrived, containsPair('sheephead.session', 'mine'));
    expect(jsonDecode(arrived['sheephead.learners']!), {
      'Zoë': {
        'unlockAll': true,
        'stars': {'trick': 3},
      },
    });
  });

  test('the address left to show has the link but nothing handed over', () {
    // Given
    final link = _leave({'sheephead.pace': '{}'}, link: '/?t=ABCD');

    // When
    final shown = _at({}).arrive(link);

    // Then
    expect(shown.toString(), 'https://sheephead.club/?t=ABCD');
  });

  test('a choice already made at the new address stays', () {
    // Given
    final arrived = {'sheephead.pace': 'new'};

    // When
    _at(arrived).arrive(_leave({'sheephead.pace': 'old'}));

    // Then
    expect(arrived['sheephead.pace'], 'new');
  });

  test('stars earned at both addresses are brought together', () {
    // Given
    final arrived = {'sheephead.learners': '{"Ann":{"stars":{"trick":1}}}'};

    // When
    _at(arrived).arrive(
      _leave({
        'sheephead.learners': '{"Ann":{"stars":{"trick":3,"follow":2}}}',
      }),
    );

    // Then
    final ann = (jsonDecode(arrived['sheephead.learners']!) as Map)['Ann'];
    expect((ann as Map)['stars'], {'trick': 3, 'follow': 2});
  });

  test('things move in once: signing out later is not undone', () {
    // Given
    final arrived = <String, String>{};
    final link = _leave({'sheephead.session': 'mine'});
    _at(arrived).arrive(link);
    arrived['sheephead.session'] = '';

    // When
    _at(arrived).arrive(link);

    // Then
    expect(arrived['sheephead.session'], '');
  });

  test('an ordinary link is left alone', () {
    // Given
    final kept = <String, String>{};
    final link = Uri.parse('https://sheephead.club/?t=ABCD#/');

    // When
    final shown = _at(kept).arrive(link);

    // Then
    expect(shown, link);
    expect(kept, isEmpty);
  });

  test('a damaged handover brings nothing and stops nothing', () {
    // Given
    final kept = <String, String>{};

    // When
    final shown = _at(
      kept,
    ).arrive(Uri.parse('https://sheephead.club/#moved=nonsense!'));

    // Then
    expect(shown.toString(), 'https://sheephead.club/');
    expect(kept, isEmpty);
  });

  test('only the game\'s own things are taken in', () {
    // Given
    final kept = <String, String>{};

    // When
    _at(kept).arrive(_leave({'other': 'x', 'sheephead.pace': 'y'}));

    // Then
    expect(kept.containsKey('other'), isFalse);
    expect(kept['sheephead.pace'], 'y');
  });
}
