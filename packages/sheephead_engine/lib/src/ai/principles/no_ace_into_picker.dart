import '../../card.dart';
import '../../command.dto.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'card_values.interface.dart';
import 'table_read.dto.dart';
import 'table_reader.interface.dart';

/// Don't lead an ace into the picker: when the picker plays last to a
/// defender's lead, they see every card before deciding whether 11 points
/// are worth a trump. Lead a low fail card and keep the ace (v24,
/// 2026-12-31; see `AI_PRINCIPLES.md`).
class NoAceIntoPicker implements IAdvisor {
  const NoAceIntoPicker(this._inner, this._reader, this._values);

  final IAdvisor _inner;
  final ITableReader _reader;
  final ICardValues _values;

  @override
  AdviceDto? advise(PlayerViewDto view) {
    final advice = _inner.advise(view);
    final phase = view.phase;
    final chosen = advice?.command;
    if (advice == null ||
        chosen is! PlayCardCommandDto ||
        phase is! TrickPlayPhaseViewDto ||
        view.isLeaster) {
      return advice;
    }
    final low = _lowFail(_reader.read(view, phase), chosen.card);
    if (low == null) return advice;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: view.id, card: low),
      summary: 'Lead the ${low.label}',
      reasons: [
        'The picker plays last to this trick: led the '
            '${chosen.card.label}, they would see every card first and could '
            'trump in for its ${_values.points(chosen.card)} points.',
        'Lead the ${low.label} and keep the ${chosen.card.label} for a trick '
            'your side can win.',
      ],
    );
  }

  Card? _lowFail(TableReadDto read, Card chosen) {
    if (read.role != PlayRole.defender || read.trick.isNotEmpty) return null;
    if (!read.isPickerLast) return null;
    if (_values.isTrump(chosen) || chosen.rank != Rank.ace) return null;
    final low = [
      for (final c in read.legalCards)
        if (!_values.isTrump(c) && _values.points(c) == 0) c,
    ];
    return low.isEmpty ? null : _values.cheapest(low);
  }
}
