import '../../card.dart';
import '../../command.dto.dart';
import '../../game_config.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../../trump_evaluator.interface.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import '../hand_evaluator.interface.dart';

/// Buries the way the strategy guide does: keep as much trump as possible,
/// leave the fail cards in as few suits as possible, and bank the most
/// valuable, lowest-ranking cards. Chops when the hand holds enough sure
/// tricks to win alone.
class GuideBuryAdvisor implements IAdvisor {
  const GuideBuryAdvisor(
    this._config,
    this._trump,
    this._hands, {
    this.sureTricksToChop = 4,
    this.chopStrength = 12,
    this.aceKeepWorth = 12,
  });

  final GameConfig _config;
  final ITrumpEvaluator _trump;
  final IHandEvaluator _hands;

  /// Unbeatable tricks in hand needed to go alone.
  final int sureTricksToChop;

  /// Or: a hand this strong (see [IHandEvaluator]) is worth chopping too.
  final int chopStrength;

  /// What keeping a fail ace is worth against burying it: more than its 11
  /// points, because an ace can take a trick of its own. Tuned by duel.
  final int aceKeepWorth;

  @override
  AdviceDto advise(PlayerViewDto view) {
    final phase = view.phase as BuryPhaseViewDto;
    final hand = view.hand;

    List<Card>? best;
    var bestScore = 0;
    for (var i = 0; i < hand.length; i++) {
      for (var j = i + 1; j < hand.length; j++) {
        final pair = [hand[i], hand[j]];
        final score = _score(pair, hand);
        if (best == null || score > bestScore) {
          best = pair;
          bestScore = score;
        }
      }
    }
    final buried = best!;
    final kept = [
      for (final c in hand)
        if (!buried.contains(c)) c,
    ];

    final isAnnounced = buried.any(phase.announcedBuryCards.contains);
    final sure = _sureTricks(kept);
    final strength = _hands.strength(kept);
    final isChopping =
        phase.isChopAllowed &&
        (sure >= sureTricksToChop || strength >= chopStrength);
    final suits = _failSuits(kept);

    return AdviceDto(
      command: BuryCommandDto(
        playerId: view.id,
        cards: buried,
        chop: isChopping || isAnnounced,
      ),
      summary:
          'Bury ${buried.map((c) => c.label).join(' and ')}'
          '${isChopping ? ' and chop' : ''}',
      reasons: [
        'Burying them banks ${buried.map(_trump.cardPoints).fold(0, _sum)} '
            'points for the end of the hand.',
        for (final ace in kept)
          if (ace.rank == Rank.ace && !_trump.isTrump(ace))
            'Keep the ${ace.label}: an ace can take a trick of its own, '
                'worth more than its 11 points in the bury.',
        switch (suits.length) {
          0 => 'You keep nothing but trump.',
          1 =>
            'You keep only ${suits.single.name} as fail, so you are '
                'hard to attack.',
          _ => 'You keep ${suits.length} fail suits.',
        },
        if (isChopping && sure >= sureTricksToChop)
          'With the top $sure trump you win $sure tricks whatever happens: '
              'enough to go alone.'
        else if (isChopping)
          'Chop: the hand you keep has a strength of $strength, at least the '
              '$chopStrength it takes to win alone, and going alone pays '
              'three times as much.'
        else if (phase.isChopAllowed)
          'No chop: the hand you keep has a strength of $strength (chop at '
              '$chopStrength or more) and $sure of the $sureTricksToChop sure '
              'tricks that would also do. Going alone pays three times as '
              'much but needs about two more trump than playing with a '
              'partner. (Strength counts 3 for each of the top five trump, 2 '
              'for each jack, 1 for any other trump or fail ace.)'
        else
          'You hold the J♦, so you cannot chop: there is no partner to cut '
              'off, and you are playing alone already.',
      ],
    );
  }

  int _sum(int a, int b) => a + b;

  /// Higher is a better pair to bury.
  int _score(List<Card> pair, List<Card> hand) {
    final kept = [
      for (final c in hand)
        if (!pair.contains(c)) c,
    ];
    var score = 0;
    for (final card in pair) {
      if (card == _config.partnerCard) score -= 1000;
      if (_trump.isTrump(card)) {
        score -= 100 + (_trump.trumpRank(card) ?? 0);
      } else {
        score += _trump.cardPoints(card);
        // An ace wins tricks of its own; a low card never will.
        if (card.rank == Rank.ace) score -= aceKeepWorth;
      }
    }
    return score - 15 * _failSuits(kept).length;
  }

  Set<Suit> _failSuits(List<Card> cards) => {
    for (final c in cards)
      if (!_trump.isTrump(c)) c.suit,
  };

  /// The top trump held in an unbroken run from the very top: each wins a
  /// trick no matter what.
  int _sureTricks(List<Card> hand) {
    var run = 0;
    for (final card in _config.trumpOrder) {
      if (!hand.contains(card)) break;
      run++;
    }
    return run;
  }
}
