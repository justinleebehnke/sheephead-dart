import '../../card.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import 'table_read.dto.dart';
import 'table_reader.interface.dart';

/// The secret partner keeps the partner card hidden: while any other card
/// can be played, principles don't see the J♦ as playable. (From a tutor's
/// lesson; under test.)
class HiddenPartnerCardReader implements ITableReader {
  const HiddenPartnerCardReader(this._inner, this._partnerCard);

  final ITableReader _inner;
  final Card _partnerCard;

  @override
  TableReadDto read(PlayerViewDto view, TrickPlayPhaseViewDto phase) {
    final r = _inner.read(view, phase);
    if (r.role != PlayRole.partner || r.isPartnerRevealed) return r;
    if (!r.legalCards.contains(_partnerCard) || r.legalCards.length < 2) {
      return r;
    }
    List<Card> without(List<Card> cards) => [
      for (final c in cards)
        if (c != _partnerCard) c,
    ];
    return TableReadDto(
      playerId: r.playerId,
      hand: r.hand,
      legalCards: without(r.legalCards),
      trick: r.trick,
      isLeaster: r.isLeaster,
      role: r.role,
      isGoingAlone: r.isGoingAlone,
      isPartnerRevealed: r.isPartnerRevealed,
      friends: r.friends,
      playersAfter: r.playersAfter,
      isPickerLast: r.isPickerLast,
      outstandingTrump: r.outstandingTrump,
      bossTrump: r.bossTrump,
      ledSuits: r.ledSuits,
      pickerVoidSuits: r.pickerVoidSuits,
      winning: r.winning,
      trickPoints: r.trickPoints,
      winningCards: without(r.winningCards),
      isWinnerUnbeatable: r.isWinnerUnbeatable,
      friendThrowSuits: r.friendThrowSuits,
      trumpVoids: r.trumpVoids,
      isWinnerSafe: r.isWinnerSafe,
      isPickerOutOfTrump: r.isPickerOutOfTrump,
      isTrickTaken: r.isTrickTaken,
      sidePoints: r.sidePoints,
      enemyPoints: r.enemyPoints,
      areEnemiesOutOfTrump: r.areEnemiesOutOfTrump,
    );
  }
}
