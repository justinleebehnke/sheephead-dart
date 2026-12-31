import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';
import '../support/trick_view.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);

/// Plays the first legal card, noting every view it was asked about.
class _FirstCard implements IAdvisor {
  final asked = <PlayerViewDto>[];

  @override
  AdviceDto advise(PlayerViewDto view) {
    asked.add(view);
    final phase = view.phase as TrickPlayPhaseViewDto;
    return AdviceDto(
      command: PlayCardCommandDto(
        playerId: view.id,
        card: phase.legalCards.first,
      ),
      summary: '',
      reasons: const [],
    );
  }
}

/// Two tricks to go: the viewer (picker: left) leads.
final _view = trickView(
  hand: 'QC AS',
  history: ['9C KC AC 10C', '9H KH 10H AH', '9S KS 10S 8D', '9D 10D KD AD'],
);
final _deal = ImaginedDealDto(
  hands: [cards('QC AS'), cards('7D JD'), cards('QS JH'), cards('QH JS')],
  bury: cards('QD JC'),
);

(List<TakenTrickDto>, _FirstCard) _play(String first) {
  final advisor = _FirstCard();
  final tricks = HandPlayout(
    advisor,
    ImaginedView(GameConfig.spitzer4()),
    const FollowSuitRules(_trump),
    const TrickResolver(_trump),
    _trump,
  ).play(soFar(_view), _deal, card(first));
  return (tricks, advisor);
}

void main() {
  test('plays the card asked about, then the hand to its end', () {
    // When
    final (tricks, _) = _play('QC');

    // Then
    expect(tricks, hasLength(6));
    expect([for (final p in tricks[4].plays) p.card], cards('QC 7D QS QH'));
    expect([for (final p in tricks[5].plays) p.card], cards('AS JD JH JS'));
  });

  test('the winner of a trick leads the next', () {
    // When: the left player's 7♦ takes the A♠
    final (tricks, _) = _play('AS');

    // Then
    expect(tricks[4].winnerId, const PlayerId(1));
    expect(tricks[5].plays.first.card, card('JD'));
  });

  test('counts the card points of each trick', () {
    // When
    final (tricks, _) = _play('QC');

    // Then
    expect(tricks[4].points, 9);
    expect(tricks[5].points, 17);
  });

  test('each player is asked on their own hand only', () {
    // When
    final (_, advisor) = _play('AS');

    // Then
    expect(advisor.asked.first.id, const PlayerId(1));
    expect(advisor.asked.first.hand, cards('7D JD'));
    expect(advisor.asked.map((v) => v.revealed), everyElement(isNull));
  });

  test('only the picker is told the bury, and only the partner that they '
      'are it', () {
    // When: the picker (left) holds the J♦; ask everyone
    final views = [
      for (var seat = 0; seat < 4; seat++)
        ImaginedView(GameConfig.spitzer4()).of(
          seat,
          soFar(_view),
          ImaginedDealDto(
            hands: [
              cards('QC AS'),
              cards('7D JH'),
              cards('QS JD'),
              cards('QH JS'),
            ],
            bury: cards('QD JC'),
          ),
          hand: const [],
          legalCards: const [],
          trick: const [],
          history: const [],
        ),
    ];

    // Then
    expect([for (final v in views) v.myBury.length], [0, 2, 0, 0]);
    expect([for (final v in views) v.isIPicker], [false, true, false, false]);
    expect([for (final v in views) v.isIPartner], [false, false, true, false]);
  });
}
