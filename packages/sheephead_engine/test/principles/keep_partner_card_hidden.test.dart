import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

const _me = PlayerId(0);
const _left = PlayerId(1);
const _across = PlayerId(2);
const _right = PlayerId(3);

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _values = CardValues(_trump, TrickResolver(_trump));

/// Always answers with [name], as the rest of the play rules would.
class _FakePlay implements IAdvisor {
  _FakePlay(this.name);
  final String name;

  @override
  AdviceDto advise(PlayerViewDto view) => AdviceDto(
    command: PlayCardCommandDto(playerId: _me, card: card(name)),
    summary: 'Lead it',
    reasons: const ['Lead trump.'],
  );
}

/// The viewer holds [hand] and is to play; by default the picker, on lead,
/// with the J♦ kept secretly.
PlayerViewDto _view({
  String hand = 'JD JS JH 8D AS',
  bool isPicker = true,
  bool isAlone = false,
  bool isRobbed = false,
  List<PlayedCardDto> trick = const [],
  String played = '',
}) => PlayerViewDto(
  id: _me,
  hand: cards(hand),
  opponents: [
    for (final (id, seat) in [
      (_left, RelativeSeat.left),
      (_across, RelativeSeat.across),
      (_right, RelativeSeat.right),
    ])
      SeatedPlayer(
        id: id,
        seat: seat,
        isPassed: false,
        isDealer: false,
        isPicker: !isPicker && id == _right,
        isGoingAlone: false,
      ),
  ],
  isMyTurnToAct: true,
  isIPicker: isPicker,
  isIGoingAlone: isAlone,
  isIRobbed: isRobbed,
  phase: TrickPlayPhaseViewDto(
    trick: trick,
    legalCards: cards(hand),
    history: [
      if (played.isNotEmpty)
        TakenTrickDto(
          plays: [
            for (final (i, c) in cards(played).indexed)
              PlayedCardDto(playerId: PlayerId(i + 1), card: c),
          ],
          winnerId: _left,
          points: 0,
        ),
    ],
  ),
);

Card? _led(AdviceDto? advice) => switch (advice?.command) {
  PlayCardCommandDto(:final card) => card,
  _ => null,
};

AdviceDto? _advise(PlayerViewDto view, {String chosen = 'JD'}) =>
    KeepPartnerCardHidden(_FakePlay(chosen), _values, card('JD')).advise(view);

void main() {
  test('a picker secretly holding the J♦ leads the J♥ instead, a card '
      'of equal power and points', () {
    // When
    final advice = _advise(_view());

    // Then
    expect(_led(advice), card('JH'));
  });

  test('leads the J♦ rather than a weaker trump', () {
    // When
    final advice = _advise(_view(hand: 'JD QS 8D AS'));

    // Then
    expect(_led(advice), card('JD'));
  });

  test('on the first trick, leads another jack though a card between them '
      'is unseen', () {
    // When
    final advice = _advise(_view(hand: 'JD JS 8D AS'));

    // Then
    expect(_led(advice), card('JS'));
  });

  test('on the first trick, leads the lowest of its other jacks', () {
    // When
    final advice = _advise(_view(hand: 'JD JS JC AS'));

    // Then
    expect(_led(advice), card('JS'));
  });

  test('after the first trick, leads the J♦ rather than a stronger jack '
      'while a card between them is unseen', () {
    // When
    final advice = _advise(_view(hand: 'JD JS 8D AS', played: 'QC'));

    // Then
    expect(_led(advice), card('JD'));
  });

  test('a picker whose blind was stolen has nothing to hide on the first '
      'trick', () {
    // When
    final advice = _advise(_view(hand: 'JD JS 8D AS', isRobbed: true));

    // Then
    expect(_led(advice), card('JD'));
  });

  test('leads a stronger jack once every card between them is seen', () {
    // When
    final advice = _advise(_view(hand: 'JD JS 8D AS', played: 'JH'));

    // Then
    expect(_led(advice), card('JS'));
  });

  test('leads the J♦ rather than the A♦, equal in power but worth more '
      'points', () {
    // When
    final advice = _advise(_view(hand: 'JD AD 8D AS'));

    // Then
    expect(_led(advice), card('JD'));
  });

  test('says why: the defenders cannot be sure the picker is alone', () {
    // When
    final advice = _advise(_view());

    // Then
    expect(advice!.reasons.join(' '), contains("can't be sure you are alone"));
  });

  test('drops the reasons given for leading the J♦', () {
    // When
    final advice = _advise(_view());

    // Then
    expect(advice!.reasons, isNot(contains('Lead trump.')));
  });

  test('leads the J♦ when it is the only trump', () {
    // When
    final advice = _advise(_view(hand: 'JD AS 10H'));

    // Then
    expect(_led(advice), card('JD'));
  });

  test('leaves any other card alone', () {
    // When
    final advice = _advise(_view(), chosen: 'JS');

    // Then
    expect(_led(advice), card('JS'));
  });

  test('has nothing to hide once the picker has announced going alone', () {
    // When
    final advice = _advise(_view(isAlone: true));

    // Then
    expect(_led(advice), card('JD'));
  });

  test('only changes a lead', () {
    // When
    final advice = _advise(
      _view(
        trick: [PlayedCardDto(playerId: _right, card: card('QC'))],
      ),
    );

    // Then
    expect(_led(advice), card('JD'));
  });

  test('is only for the picker', () {
    // When
    final advice = _advise(_view(isPicker: false));

    // Then
    expect(_led(advice), card('JD'));
  });
}
