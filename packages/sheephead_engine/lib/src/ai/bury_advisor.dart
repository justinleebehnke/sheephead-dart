import '../card.dart';
import '../command.dto.dart';
import '../game_config.dart';
import '../phase_view.dto.dart';
import '../player_view.dto.dart';
import '../trump_evaluator.interface.dart';
import 'advice.dto.dart';
import 'advisor.interface.dart';
import 'hand_evaluator.interface.dart';

/// Bury points that would otherwise be at risk, keep trump, and go alone
/// only with an overwhelming hand.
class BuryAdvisor implements IAdvisor {
  const BuryAdvisor(
    this._config,
    this._trump,
    this._hands, {
    required int chopThreshold,
  }) : _chopThreshold = chopThreshold;

  final GameConfig _config;
  final ITrumpEvaluator _trump;
  final IHandEvaluator _hands;
  final int _chopThreshold;

  @override
  AdviceDto advise(PlayerViewDto view) {
    final phase = view.phase as BuryPhaseViewDto;
    // Best to bury first; equal cards keep their order in the hand.
    final order = [for (var i = 0; i < view.hand.length; i++) i]
      ..sort((a, b) {
        final difference =
            _buryValue(view.hand[b], view.hand) -
            _buryValue(view.hand[a], view.hand);
        return difference != 0 ? difference : a - b;
      });
    final ranked = [for (final i in order) view.hand[i]];
    final buried = ranked.take(_config.blindSize).toList();
    final kept = ranked.skip(_config.blindSize).toList();

    final strength = _hands.strength(kept);
    final isAnnouncementRequired = buried.any(
      phase.announcedBuryCards.contains,
    );
    final isChopping = phase.isChopAllowed && strength >= _chopThreshold;

    return AdviceDto(
      command: BuryCommandDto(
        playerId: view.id,
        cards: buried,
        chop: isChopping || isAnnouncementRequired,
      ),
      summary:
          'Bury ${buried.map((c) => c.label).join(' and ')}'
          '${isChopping ? ' and chop' : ''}',
      reasons: [
        for (final card in buried) _reason(card, view.hand),
        if (isChopping)
          'With a strength of $strength you can win this alone, and alone '
              'pays more.',
      ],
    );
  }

  /// Higher means a better card to bury.
  int _buryValue(Card card, List<Card> hand) {
    if (card == _config.partnerCard) return -1000;
    final trumpRank = _trump.trumpRank(card);
    if (trumpRank != null) return -100 - trumpRank;
    final points = _trump.cardPoints(card);
    // An ace usually wins its own trick, so it is worth less in the bury
    // than a ten that would have to be protected.
    final value = card.rank == Rank.ace ? 6 : points;
    return value + (_isVoiding(card, hand) ? 5 : 0);
  }

  bool _isVoiding(Card card, List<Card> hand) {
    var sameSuit = 0;
    for (final other in hand) {
      if (!_trump.isTrump(other) && other.suit == card.suit) sameSuit++;
    }
    return sameSuit <= _config.blindSize;
  }

  String _reason(Card card, List<Card> hand) {
    if (_trump.isTrump(card)) {
      return '${card.label} is your weakest trump; you have no fail left '
          'to bury.';
    }
    final points = _trump.cardPoints(card);
    final voiding = _isVoiding(card, hand)
        ? ' and helps you run out of ${card.suit.name} so you can trump it'
        : '';
    return 'Burying ${card.label} banks $points points$voiding.';
  }
}
