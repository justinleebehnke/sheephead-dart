import '../../card.dart';
import '../../command.dto.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../../trump_evaluator.interface.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'bury_judge.interface.dart';

/// Buries and chops by the AI's judgement ([IBuryJudge]) and explains
/// the choice.
class GuideBuryAdvisor implements IAdvisor {
  const GuideBuryAdvisor(this._trump, this._judge);

  final ITrumpEvaluator _trump;
  final IBuryJudge _judge;

  @override
  AdviceDto advise(PlayerViewDto view) {
    final phase = view.phase as BuryPhaseViewDto;
    final hand = view.hand;

    List<Card>? best;
    var bestScore = 0;
    for (var i = 0; i < hand.length; i++) {
      for (var j = i + 1; j < hand.length; j++) {
        final pair = [hand[i], hand[j]];
        final score = _judge.score(pair, hand);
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
    final seat = view.opponents.where((o) => o.isPassed).length;
    final count = _judge.chopCount(kept);
    final need = _judge.chopNeed(seat);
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

  Set<Suit> _failSuits(List<Card> cards) => {
    for (final c in cards)
      if (!_trump.isTrump(c)) c.suit,
  };
}
