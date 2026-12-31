import '../ai/advisor.interface.dart';
import '../card.dart';
import '../command.dto.dart';
import '../phase_view.dto.dart';
import '../played_card.dto.dart';
import '../player_id.dart';
import '../player_score.dart';
import '../player_view.dto.dart';
import '../revealed_cards.dto.dart';
import '../seated_player.dart';
import 'hand_record.dto.dart';
import 'hand_review.dto.dart';
import 'hand_reviewer.interface.dart';
import 'move_matcher.interface.dart';

/// Keeps the states worth stopping at: the deal, every move, every trick
/// the game played by itself, and the result.
class HandReviewer implements IHandReviewer {
  const HandReviewer(this._advisor, this._moves);

  final IAdvisor _advisor;
  final IMoveMatcher _moves;

  @override
  HandReviewDto review(HandRecordDto hand) {
    final partner = _partner(hand.frames.last.table);
    final steps = <HandReviewStepDto>[];
    for (final (i, frame) in hand.frames.indexed) {
      final phase = frame.table.phase;
      final isTrickOver = phase is TrickResultPhaseViewDto;
      final isLast = i == hand.frames.length - 1;
      if (i > 0 && frame.move == null && !isTrickOver && !isLast) continue;
      steps.add(_step(frame, steps.lastOrNull, partner));
    }
    return HandReviewDto(steps: steps);
  }

  HandReviewStepDto _step(
    HandFrameDto frame,
    HandReviewStepDto? before,
    PlayerId? partner,
  ) {
    final table = frame.table;
    final phase = table.phase;
    final hands = _hands(table);
    final trick = _trick(frame, hands, before);
    final isNewTrick =
        trick.isNotEmpty &&
        (before == null ||
            before.trick.isEmpty ||
            before.trickWinnerId != null);
    final picker = _seat(table, table.isIPicker, (o) => o.isPicker);
    final move = frame.move;
    final seen = frame.seenBefore;
    final advice = move == null || seen == null ? null : _advisor.advise(seen);
    return HandReviewStepDto(
      hands: hands,
      blind: table.revealed!.blind,
      buried: table.revealed!.buried,
      trick: trick,
      trickNumber: (before?.trickNumber ?? 0) + (isNewTrick ? 1 : 0),
      trickWinnerId: switch (phase) {
        TrickResultPhaseViewDto(:final trickWinnerId) => trickWinnerId,
        _ => null,
      },
      dealerId:
          table.sittingOutId ??
          _seat(table, table.isIDealer, (o) => o.isDealer),
      pickerId: picker,
      partnerId: picker == null ? null : partner,
      stealerId: _seat(table, table.isIStealer, (o) => o.isStealer),
      isGoingAlone:
          table.isIGoingAlone || table.opponents.any((o) => o.isGoingAlone),
      move: move,
      aiChoice: advice?.command,
      isAsAi: advice != null && _moves.isAsGood(move!, advice.command, seen!),
      summary: advice?.summary ?? '',
      reasons: advice?.reasons ?? const [],
      results: switch (phase) {
        HandResultPhaseViewDto(:final results) ||
        LeasterResultPhaseViewDto(:final results) => results,
        _ => const <PlayerScore>[],
      },
    );
  }

  List<RevealedHandDto> _hands(PlayerViewDto table) => [
    for (final hand in table.revealed!.hands)
      if (hand.playerId != table.sittingOutId) hand,
  ];

  /// The cards on the table. A finished trick is no longer laid out in the
  /// view, so it is put together from the step before.
  List<PlayedCardDto> _trick(
    HandFrameDto frame,
    List<RevealedHandDto> hands,
    HandReviewStepDto? before,
  ) => switch ((frame.table.phase, frame.move)) {
    (TrickPlayPhaseViewDto(:final trick), _) => trick,
    (
      TrickResultPhaseViewDto(),
      PlayCardCommandDto(:final playerId, :final card),
    ) =>
      [...before!.trick, PlayedCardDto(playerId: playerId, card: card)],
    (TrickResultPhaseViewDto(), _) => _playedByItself(hands, before!),
    _ => const [],
  };

  /// A trick the game played by itself: the one card that left each hand,
  /// from the last trick's winner on.
  List<PlayedCardDto> _playedByItself(
    List<RevealedHandDto> hands,
    HandReviewStepDto before,
  ) {
    final lead = before.hands.indexWhere(
      (h) => h.playerId == before.trickWinnerId,
    );
    return [
      for (var k = 0; k < before.hands.length; k++)
        if ((lead + k) % before.hands.length case final i)
          for (final Card card in before.hands[i].cards)
            if (!hands[i].cards.contains(card))
              PlayedCardDto(playerId: before.hands[i].playerId, card: card),
    ];
  }

  /// The partner as the finished hand showed them; null when there was none.
  PlayerId? _partner(PlayerViewDto end) =>
      _seat(end, end.isIPartner, (o) => o.isPartner);

  /// The seat with a role: the view's own when [isViewer], else the
  /// opponent who has it.
  PlayerId? _seat(
    PlayerViewDto view,
    bool isViewer,
    bool Function(SeatedPlayer) has,
  ) => isViewer ? view.id : view.opponents.where(has).firstOrNull?.id;
}
