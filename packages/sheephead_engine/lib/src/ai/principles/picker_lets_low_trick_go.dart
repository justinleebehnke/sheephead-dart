import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Picker playing last to a fail lead it can only win by trumping: when the
/// trick is cheap, throw a fail card and keep the trump for richer tricks.
/// (Found by the trained network; under test.)
class PickerLetsLowTrickGo implements IPlayPrinciple {
  const PickerLetsLowTrickGo(this._values, {this.maxPoints = 15});

  final ICardValues _values;

  /// Only tricks worth at most this many points are let go.
  final int maxPoints;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.picker || read.trick.isEmpty) return null;
    if (read.playersAfter.isNotEmpty) return null;
    if (_values.isTrump(read.trick.first.card)) return null;
    if (read.trickPoints > maxPoints) return null;
    final trumpWinners = read.winningCards.where(_values.isTrump).toList();
    if (trumpWinners.isEmpty) return null;
    final fails = [
      for (final c in read.legalCards)
        if (!_values.isTrump(c)) c,
    ];
    if (fails.isEmpty) return null;
    final card = _values.cheapest(fails);
    final trump = _values.weakest(trumpWinners);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Throw the ${card.label}',
      reasons: [
        'You play last and could trump this trick, but it is worth only '
            '${read.trickPoints} points.',
        'Keep the ${trump.label} for a richer trick and throw the '
            '${card.label} instead.',
      ],
    );
  }
}
