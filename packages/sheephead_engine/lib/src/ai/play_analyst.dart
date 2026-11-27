import '../phase_view.dto.dart';
import '../played_card.dto.dart';
import '../player_view.dto.dart';
import '../seated_player.dart';
import '../trick_resolver.interface.dart';
import '../trump_evaluator.interface.dart';
import 'play_analyst.interface.dart';
import 'play_situation.dto.dart';

class PlayAnalyst implements IPlayAnalyst {
  const PlayAnalyst(this._resolver, this._trump);

  final ITrickResolver _resolver;
  final ITrumpEvaluator _trump;

  @override
  PlaySituationDto analyze(PlayerViewDto view, TrickPlayPhaseViewDto phase) {
    final trick = phase.trick;
    final isStolen = view.isIStealer || view.opponents.any((o) => o.isStealer);
    final isOnPickingSide =
        view.isIStealer || (!isStolen && (view.isIPicker || view.isIPartner));

    PlayedCardDto? best;
    var trickPoints = 0;
    for (final play in trick) {
      trickPoints += _trump.cardPoints(play.card);
      if (best == null ||
          _resolver.beats(play.card, best.card, trick.first.card)) {
        best = play;
      }
    }

    return PlaySituationDto(
      hand: view.hand,
      legalCards: phase.legalCards,
      isLeading: trick.isEmpty,
      isLastToPlay: trick.length == view.opponents.length,
      isOnPickingSide: isOnPickingSide,
      isTeammateWinning:
          best != null && _isTeammate(view, best, isStolen: isStolen),
      trickPoints: trickPoints,
      winningCards: [
        if (best != null)
          for (final card in phase.legalCards)
            if (_resolver.beats(card, best.card, trick.first.card)) card,
      ],
    );
  }

  bool _isTeammate(
    PlayerViewDto view,
    PlayedCardDto play, {
    required bool isStolen,
  }) {
    final SeatedPlayer other = view.opponents.firstWhere(
      (o) => o.id.value == play.playerId.value,
    );
    // In a Leaster every player is on their own.
    if (view.isLeaster) return false;
    // After a steal it is the stealer against everyone else.
    if (isStolen) return !view.isIStealer && !other.isStealer;
    if (view.isIPicker) return other.isPartner;
    if (view.isIPartner) return other.isPicker;
    // A defender cannot know a hidden partner, and treats every non-picker
    // as an ally until the partner card shows up.
    return !other.isPicker && !other.isPartner;
  }
}
