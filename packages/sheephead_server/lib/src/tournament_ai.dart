import 'ai_scorer.interface.dart';
import 'record_store.interface.dart';
import 'tournament.dto.dart';
import 'tournament_ai.interface.dart';

/// Plays a tournament's hands with the AI the first time it is asked, and
/// keeps the score, so an AI deployed later doesn't change it.
/// Each AI needs a store of its own.
class TournamentAi implements ITournamentAi {
  const TournamentAi(this.name, this._scorer, this._store);

  @override
  final String name;

  final IAiScorer _scorer;
  final IRecordStore _store;

  @override
  int points(TournamentDto tournament) {
    for (final r in _store.all()) {
      if (r case {
        'id': final String id,
        'points': final int points,
      } when id == tournament.id) {
        return points;
      }
    }
    var total = 0;
    for (final (i, seed) in tournament.seeds.indexed) {
      total += _scorer.aiPoints(seed, i % 4);
    }
    _store.add(tournament.id, {'id': tournament.id, 'points': total});
    return total;
  }
}
