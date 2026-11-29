import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'play_principle.interface.dart';
import 'table_reader.interface.dart';

/// Plays by an ordered list of principles: the first that applies to what
/// the player knows decides the card and explains it.
class PrincipledPlayAdvisor implements IAdvisor {
  const PrincipledPlayAdvisor(this._reader, this._principles);

  final ITableReader _reader;
  final List<IPlayPrinciple> _principles;

  @override
  AdviceDto? advise(PlayerViewDto view) {
    final phase = view.phase;
    if (phase is! TrickPlayPhaseViewDto) return null;
    final read = _reader.read(view, phase);
    for (final principle in _principles) {
      final advice = principle.advise(read);
      if (advice != null) return advice;
    }
    return null;
  }
}
