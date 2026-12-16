import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

const _me = PlayerId(0);

/// Always leads the Q♣, explaining itself in [reasons].
class _FakePlay implements IAdvisor {
  @override
  AdviceDto advise(PlayerViewDto view) => const AdviceDto(
    command: PlayCardCommandDto(
      playerId: _me,
      card: Card(Suit.clubs, Rank.queen),
    ),
    summary: 'Lead the Q♣',
    reasons: ['Lead trump.'],
  );
}

/// Answers [equal] for every card.
class _FakeEqualCards implements IEqualCards {
  _FakeEqualCards(this.equal);
  final String equal;

  @override
  List<Card> equalTo(Card card, PlayerViewDto view) => cards(equal);
}

final _view = PlayerViewDto(
  id: _me,
  hand: cards('QC 7D QS AS'),
  opponents: const [],
  isMyTurnToAct: true,
  phase: TrickPlayPhaseViewDto(trick: const [], legalCards: cards('QC 7D QS')),
);

AdviceDto? _advise(String equal) =>
    NameEqualCards(_FakePlay(), _FakeEqualCards(equal)).advise(_view);

void main() {
  test('names every equal card in the summary', () {
    // When
    final advice = _advise('QC 7D QS');

    // Then
    expect(advice!.summary, 'Lead the Q♣, the 7♦ or the Q♠');
  });

  test('says the equal cards are interchangeable', () {
    // When
    final advice = _advise('QC 7D QS');

    // Then
    expect(
      advice!.reasons.last,
      'The Q♣, the 7♦ and the Q♠ are equal here: any of them will do.',
    );
  });

  test('two equal cards: either will do', () {
    // When
    final advice = _advise('QC QS');

    // Then
    expect(
      advice!.reasons.last,
      'The Q♣ and the Q♠ are equal here: either will do.',
    );
  });

  test('keeps the reasons for the chosen card', () {
    // When
    final advice = _advise('QC QS');

    // Then
    expect(advice!.reasons.first, 'Lead trump.');
  });

  test('leaves a card with no equal alone', () {
    // When
    final advice = _advise('QC');

    // Then
    expect(advice!.summary, 'Lead the Q♣');
  });

  test('still plays the card that was chosen', () {
    // When
    final advice = _advise('QC 7D QS');

    // Then
    expect((advice!.command as PlayCardCommandDto).card, card('QC'));
  });
}
