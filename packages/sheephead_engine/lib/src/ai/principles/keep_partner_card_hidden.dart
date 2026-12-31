import '../../card.dart';
import '../../command.dto.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'card_values.interface.dart';

/// A picker secretly holding the partner card (J♦) never leads it when an
/// equal card will do: while it is unseen, each defender must suspect the
/// others of being the partner and holds back their points. An equal card
/// is a trump worth the same points with no unseen card ranked between it
/// and the J♦ (e.g. the J♥ in the same hand), so the swap costs nothing.
/// Swapping for a weaker or stronger trump on any trick lost to beginners
/// and older AIs in duels (2026-12-08), so the J♦ is led then.
///
/// On the first trick any other jack will do (v22): opening with the J♦ told
/// the whole table the picker is alone, and players noticed. It costs next
/// to nothing; see `AI_PRINCIPLES.md`.
class KeepPartnerCardHidden implements IAdvisor {
  const KeepPartnerCardHidden(this._inner, this._values, this._partnerCard);

  final IAdvisor _inner;
  final ICardValues _values;
  final Card _partnerCard;

  @override
  AdviceDto? advise(PlayerViewDto view) {
    final advice = _inner.advise(view);
    final phase = view.phase;
    if (advice == null || phase is! TrickPlayPhaseViewDto) return advice;
    if (!view.isIPicker || view.isIGoingAlone || phase.trick.isNotEmpty) {
      return advice;
    }
    final chosen = advice.command;
    if (chosen is! PlayCardCommandDto || chosen.card != _partnerCard) {
      return advice;
    }
    final card = _equalCard(view, phase) ?? _openingJack(view, phase);
    if (card == null) return advice;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: view.id, card: card),
      summary: 'Lead the ${card.label}',
      reasons: [
        'As picker, lead trump to pull the defenders\' trump.',
        'Keep the ${_partnerCard.label} hidden and lead the ${card.label} '
            'instead: while nobody has seen it, the defenders can\'t be sure '
            'you are alone, and may hold back their points.',
      ],
    );
  }

  /// The lowest other jack to open the hand with; null after the first
  /// trick, or once the blind was stolen (the picker is a defender then).
  Card? _openingJack(PlayerViewDto view, TrickPlayPhaseViewDto phase) {
    if (phase.history.isNotEmpty || view.isIRobbed) return null;
    final jacks = [
      for (final c in phase.legalCards)
        if (c.rank == Rank.jack && c != _partnerCard) c,
    ];
    return jacks.isEmpty ? null : _values.weakest(jacks);
  }

  /// A legal trump equal to the partner card, the nearest in rank; or null.
  Card? _equalCard(PlayerViewDto view, TrickPlayPhaseViewDto phase) {
    final seen = {
      ...view.hand,
      ...view.myBury,
      for (final t in phase.history) ...[for (final p in t.plays) p.card],
    };
    final rank = _values.trumpRank(_partnerCard)!;
    final ranksSeen = {for (final c in seen) ?_values.trumpRank(c)};
    Card? best;
    for (final c in phase.legalCards) {
      final r = _values.trumpRank(c);
      if (r == null || c == _partnerCard) continue;
      if (_values.points(c) != _values.points(_partnerCard)) continue;
      final (lo, hi) = r < rank ? (r, rank) : (rank, r);
      final isEqual = [
        for (var x = lo + 1; x < hi; x++) x,
      ].every(ranksSeen.contains);
      if (!isEqual) continue;
      if (best == null ||
          (r - rank).abs() < (_values.trumpRank(best)! - rank).abs()) {
        best = c;
      }
    }
    return best;
  }
}
