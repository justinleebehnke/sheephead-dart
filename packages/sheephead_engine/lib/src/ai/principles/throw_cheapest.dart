import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_names.interface.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// You can't win the trick: throw your cheapest card.
class ThrowCheapest implements IPlayPrinciple {
  const ThrowCheapest(this._values, this._names, {this.isStopperKept = false});

  final ICardValues _values;

  /// On defense, throw from a suit the picker is out of when it costs at
  /// most 4 more points, keeping cards that could stop the picker's suits
  /// (under test).
  final bool isStopperKept;
  final ICardNames _names;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.trick.isEmpty) return null;
    final cheapest = _values.cheapest(read.legalCards);
    final stopper = _keptStopper(read, cheapest);
    final choice = stopper == null
        ? _names.prefer(cheapest, read.legalCards, read.hand)
        : (
            card: stopper,
            why:
                'Throw the ${stopper.label} rather than the ${cheapest.label}: '
                'the picker is out of ${stopper.suit.name}, so the '
                '${cheapest.label} is worth keeping as a stopper in a suit '
                'the picker may still hold.',
          );
    final card = choice.card;
    final why = choice.why;
    final winning = read.winning!;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: why == null
          ? 'Throw ${_names.name(card, read.legalCards)}'
          : 'Throw the ${card.label}',
      reasons: [
        'You can\'t beat the ${winning.card.label}, so the trick goes to the '
            'other side.',
        if (_values.points(card) == 0)
          'Give them nothing: the ${card.label} carries no points.'
        else
          'Every card you can play carries points; the ${card.label} gives '
              'away the fewest (${_values.points(card)}) and keeps your more '
              'useful cards.',
        ?(why ?? _names.sameNote(card, read.legalCards)),
      ],
    );
  }

  Card? _keptStopper(TableReadDto read, Card cheapest) {
    if (!isStopperKept || read.role != PlayRole.defender) return null;
    if (_values.isTrump(cheapest) ||
        read.pickerVoidSuits.contains(cheapest.suit)) {
      return null;
    }
    final safe = [
      for (final c in read.legalCards)
        if (!_values.isTrump(c) && read.pickerVoidSuits.contains(c.suit)) c,
    ];
    if (safe.isEmpty) return null;
    final card = _values.cheapest(safe);
    return _values.points(card) - _values.points(cheapest) <= 4 ? card : null;
  }
}
