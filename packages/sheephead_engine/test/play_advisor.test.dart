import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

class _FakeAnalyst implements IPlayAnalyst {
  _FakeAnalyst({required this.isOnPickingSide});

  final bool isOnPickingSide;

  @override
  PlaySituationDto analyze(PlayerViewDto view, TrickPlayPhaseViewDto phase) =>
      PlaySituationDto(
        hand: view.hand,
        legalCards: phase.legalCards,
        isLeading: true,
        isLastToPlay: false,
        isOnPickingSide: isOnPickingSide,
        isTeammateWinning: false,
        trickPoints: 0,
        winningCards: const [],
      );
}

/// Gives one card a fixed score and has no opinion on any other.
class _Likes implements IPlayRule {
  _Likes(String text, this.score, this.reason) : _card = card(text);

  final Card _card;
  final int score;
  final String reason;

  @override
  RuleOpinionDto? judge(PlaySituationDto situation, Card card) =>
      card == _card ? RuleOpinionDto(score: score, reason: reason) : null;
}

const _id = PlayerId(3);

AdviceDto _advise({
  required List<IPlayRule> picker,
  required List<IPlayRule> defender,
  bool isOnPickingSide = false,
  String legal = 'QC AC 9S',
}) {
  return PlayAdvisor(
    _FakeAnalyst(isOnPickingSide: isOnPickingSide),
    picker,
    defender,
  ).advise(
    PlayerViewDto(
      id: _id,
      hand: cards(legal),
      opponents: const [],
      isMyTurnToAct: true,
      phase: TrickPlayPhaseViewDto(legalCards: cards(legal)),
    ),
  );
}

void main() {
  test('plays the card the rules score highest', () {
    final advice = _advise(
      picker: const [],
      defender: [_Likes('AC', 5, 'ace'), _Likes('9S', 3, 'nine')],
    );

    final command = advice.command as PlayCardCommandDto;
    expect(command.card, card('AC'));
    expect(command.playerId, _id);
    expect(advice.summary, 'Play A♣');
  });

  test('adds up the opinions of several rules', () {
    final advice = _advise(
      picker: const [],
      defender: [
        _Likes('AC', 5, 'ace'),
        _Likes('9S', 3, 'nine'),
        _Likes('9S', 3, 'nine again'),
      ],
    );

    expect((advice.command as PlayCardCommandDto).card, card('9S'));
  });

  test('a rule can talk the advisor out of a card', () {
    final advice = _advise(
      picker: const [],
      defender: [_Likes('QC', -1, 'not this')],
    );

    expect((advice.command as PlayCardCommandDto).card, card('AC'));
  });

  test('with nothing to choose between, plays the first legal card', () {
    final advice = _advise(picker: const [], defender: const []);

    expect((advice.command as PlayCardCommandDto).card, card('QC'));
    expect(advice.reasons, isEmpty);
  });

  test('gives the reasons of the rules that spoke for the chosen card', () {
    final advice = _advise(
      picker: const [],
      defender: [
        _Likes('AC', 5, 'ace'),
        _Likes('9S', 3, 'nine'),
        _Likes('AC', 1, 'also'),
      ],
    );

    expect(advice.reasons, ['ace', 'also']);
  });

  test('a defender is judged by the defender rules', () {
    final advice = _advise(
      picker: [_Likes('9S', 9, 'picker')],
      defender: [_Likes('AC', 1, 'defender')],
    );

    expect(advice.reasons, ['defender']);
  });

  test('the picking side is judged by the picker rules', () {
    final advice = _advise(
      picker: [_Likes('9S', 9, 'picker')],
      defender: [_Likes('AC', 1, 'defender')],
      isOnPickingSide: true,
    );

    expect(advice.reasons, ['picker']);
  });
}
