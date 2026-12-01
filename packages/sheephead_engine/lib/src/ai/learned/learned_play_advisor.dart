import '../../command.dto.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import '../principles/table_reader.interface.dart';
import 'network.interface.dart';
import 'play_encoder.interface.dart';

/// Card play by a network trained on look-ahead play (see `AI_PRINCIPLES.md`,
/// "Learned card play"): the legal card it scores highest.
class LearnedPlayAdvisor implements IAdvisor {
  const LearnedPlayAdvisor(this._reader, this._encoder, this._network);

  final ITableReader _reader;
  final IPlayEncoder _encoder;
  final INetwork _network;

  @override
  AdviceDto? advise(PlayerViewDto view) {
    final phase = view.phase;
    if (!view.isMyTurnToAct || phase is! TrickPlayPhaseViewDto) return null;
    final scores = _network.scores(
      _encoder.encode(view, phase, _reader.read(view, phase)),
    );
    var best = phase.legalCards.first;
    for (final card in phase.legalCards) {
      if (scores[_encoder.indexOf(card)] > scores[_encoder.indexOf(best)]) {
        best = card;
      }
    }
    return AdviceDto(
      command: PlayCardCommandDto(playerId: view.id, card: best),
      summary: 'Play ${best.label}',
      reasons: const ['The trained network rates this card highest.'],
    );
  }
}
