import '../../card.dart';
import '../../command.dto.dart';
import '../../game_config.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../../trump_evaluator.interface.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import '../principles/pick_counter.interface.dart';

/// Buries the way the strategy guide does: keep as much trump as possible,
/// leave the fail cards in as few suits as possible, and bank the most
/// valuable, lowest-ranking cards. Chops when the six cards kept reach
/// [chopCounts] on the pick count (v11), by the seat the picker chose in.
class GuideBuryAdvisor implements IAdvisor {
  const GuideBuryAdvisor(
    this._config,
    this._trump,
    this._counter, {
    this.chopCounts = const [32, 33, 32, 32],
    this.aceKeepWorth = 12,
  });

  final GameConfig _config;
  final ITrumpEvaluator _trump;
  final IPickCounter _counter;

  /// The count the kept cards need to chop, by the picker's seat (first
  /// to choose, second, third, last). Fitted to chops played out both ways.
  final List<int> chopCounts;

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
    final seat = view.opponents
        .where((o) => o.isPassed)
        .length
        .clamp(0, chopCounts.length - 1);
    final count = kept.fold(0, (s, c) => s + _counter.value(c, 0));
    final need = chopCounts[seat];
    final isChopping = phase.isChopAllowed && !isAnnounced && count >= need;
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
        if (isChopping)
          'Chop: the six cards you keep count $count, at least the $need it '
              'takes to win alone, and going alone pays three times as much.'
        else if (phase.isChopAllowed)
          'No chop: the six cards you keep count $count; chop at $need or '
              'more.'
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
}
