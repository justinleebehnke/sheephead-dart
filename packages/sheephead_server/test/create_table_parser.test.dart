import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

void main() {
  const parser = CreateTableParser(ProtocolCodec());

  CreateTableRequestDto valid(Object? body, {bool testMode = true}) =>
      (parser.parse(body, testMode: testMode) as ValidTableRequest).request;

  ParsedTableRequest parse(Object? body, {bool testMode = true}) =>
      parser.parse(body, testMode: testMode);

  test('an empty body asks for a default table', () {
    final request = valid(<String, Object?>{});
    expect(request.rounds, 4);
    expect(request.seed, isNull);
    expect(request.deal, isNull);
    expect(request.aiSeats, isEmpty);
    expect(request.gameEnd, GameEndRule.endOnSchedule);
    expect(request.allPass, AllPassRule.doubles);
    expect(request.isLeasterTricklessWinAllowed, isFalse);
    expect(request.isRoundOfDoublesCutEnabled, isTrue);
    expect(request.isTiedHandRoundOfDoubles, isTrue);
  });

  test('reads the round-of-doubles settings', () {
    final request = valid({'cutDoubles': false, 'tiedHandDoubles': false});
    expect(request.isRoundOfDoublesCutEnabled, isFalse);
    expect(request.isTiedHandRoundOfDoubles, isFalse);
  });

  test('reads the partner-odds setting, off by default', () {
    expect(valid(<String, Object?>{}).isPartnerOddsShown, isFalse);
    expect(valid({'partnerOdds': true}).isPartnerOddsShown, isTrue);
    expect(
      (parse({'partnerOdds': 'yes'}) as InvalidTableRequest).message,
      contains('partnerOdds'),
    );
  });

  test('reads the auto-play settings, both on by default', () {
    final defaults = valid(<String, Object?>{});
    expect(defaults.isLastTrickAutoPlayed, isTrue);
    expect(defaults.isAutoLayDown, isTrue);
    final off = valid({'autoLastTrick': false, 'autoLayDown': false});
    expect(off.isLastTrickAutoPlayed, isFalse);
    expect(off.isAutoLayDown, isFalse);
  });

  test('reads how many seats the table has: four, or five when the dealer '
      'sits', () {
    expect(valid(<String, Object?>{}).seatCount, 4);
    expect(valid({'seats': 5}).seatCount, 5);
    expect(
      (parse({'seats': 6}) as InvalidTableRequest).message,
      contains('seats'),
    );
    expect(
      valid({
        'seats': 5,
        'aiSeats': {'4': 'rules'},
      }).aiSeats,
      {4: AiKind.rules},
    );
    expect(
      (parse({
                'aiSeats': {'4': 'rules'},
              })
              as InvalidTableRequest)
          .message,
      contains('seat'),
    );
  });

  test('reads whether counting aids are allowed, on by default', () {
    expect(valid(<String, Object?>{}).isCountingAidAllowed, isTrue);
    expect(valid({'countingAids': false}).isCountingAidAllowed, isFalse);
    expect(
      (parse({'countingAids': 'no'}) as InvalidTableRequest).message,
      contains('countingAids'),
    );
  });

  test('reads whether the table is face up, off by default', () {
    expect(valid(<String, Object?>{}).isFaceUp, isFalse);
    expect(valid({'faceUp': true}).isFaceUp, isTrue);
  });

  test('reads whether observers are allowed, off by default', () {
    expect(valid(<String, Object?>{}).isObservingAllowed, isFalse);
    expect(valid({'allowObservers': true}).isObservingAllowed, isTrue);
  });

  test('reads the scrap-and-redeal all-pass rule', () {
    expect(valid({'allPass': 'redeal'}).allPass, AllPassRule.redeal);
  });

  test('reads the Leaster settings', () {
    final request = valid({'allPass': 'leaster', 'leasterTricklessWin': true});
    expect(request.allPass, AllPassRule.leaster);
    expect(request.isLeasterTricklessWinAllowed, isTrue);
  });

  test('reads how the game ends', () {
    expect(
      valid({'gameEnd': 'playOutDoubles'}).gameEnd,
      GameEndRule.playOutDoubles,
    );
  });

  test('reads rounds, AI seats and the test hooks', () {
    final request = valid({
      'rounds': 2,
      'seed': 9,
      'deal': 'QC 7D',
      'aiSeats': {'1': 'rules', '3': 'random'},
    });
    expect(request.rounds, 2);
    expect(request.seed, 9);
    expect(request.deal, const [
      Card(Suit.clubs, Rank.queen),
      Card(Suit.diamonds, Rank.seven),
    ]);
    expect(request.aiSeats, {1: AiKind.rules, 3: AiKind.random});
  });

  test('test hooks are forbidden outside test mode', () {
    expect(parse({'seed': 1}, testMode: false), isA<ForbiddenTableRequest>());
    expect(
      parse({'deal': 'QC'}, testMode: false),
      isA<ForbiddenTableRequest>(),
    );
    expect(valid({'rounds': 1}, testMode: false).rounds, 1);
  });

  test('explains what is wrong with a bad request', () {
    String problem(Object? body) =>
        (parse(body) as InvalidTableRequest).message;
    expect(problem('nope'), contains('object'));
    expect(problem({'rounds': 0}), contains('rounds'));
    expect(problem({'rounds': 'x'}), contains('rounds'));
    expect(problem({'seed': 'x'}), contains('seed'));
    expect(problem({'gameEnd': 'never'}), contains('gameEnd'));
    expect(problem({'allPass': 'shrug'}), contains('allPass'));
    expect(problem({'leasterTricklessWin': 'yes'}), contains('leaster'));
    expect(problem({'cutDoubles': 1}), contains('cutDoubles'));
    expect(problem({'tiedHandDoubles': 'no'}), contains('tiedHandDoubles'));
    expect(problem({'autoLastTrick': 'no'}), contains('autoLastTrick'));
    expect(problem({'autoLayDown': 1}), contains('autoLayDown'));
    expect(problem({'allowObservers': 'yes'}), contains('allowObservers'));
    expect(problem({'faceUp': 'yes'}), contains('faceUp'));
    expect(problem({'deal': 'QC ZZ'}), contains('ZZ'));
    expect(problem({'deal': 3}), contains('deal'));
    expect(
      problem({
        'aiSeats': {'4': 'rules'},
      }),
      contains('seat'),
    );
    expect(
      problem({
        'aiSeats': {'1': 'genius'},
      }),
      contains('genius'),
    );
    expect(problem({'aiSeats': <Object?>[]}), contains('aiSeats'));
  });
}
