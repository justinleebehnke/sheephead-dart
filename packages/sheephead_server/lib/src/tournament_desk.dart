import 'clock.interface.dart';
import 'record_store.interface.dart';
import 'seed_source.interface.dart';
import 'tournament.dto.dart';
import 'tournament_desk.interface.dart';

/// Tournaments of 20 rounds (80 hands), as at Gaylord, MN.
class TournamentDesk implements ITournamentDesk {
  TournamentDesk(this._store, this._clock, this._seeds, {String? adminToken})
    : _adminToken = adminToken;

  final IRecordStore _store;
  final IClock _clock;
  final ISeedSource _seeds;
  final String? _adminToken;

  /// Hands in a tournament: 20 rounds of 4.
  static const _hands = 80;

  @override
  bool create(String token, Object? json) {
    final admin = _adminToken;
    if (admin == null || admin.isEmpty || token != admin) return false;
    if (json case {
      'id': final String id,
      'name': final String name,
      'startsAt': final String startsAt,
      'endsAt': final String endsAt,
    } when id.isNotEmpty && name.isNotEmpty) {
      final starts = DateTime.tryParse(startsAt)?.toUtc();
      final ends = DateTime.tryParse(endsAt)?.toUtc();
      if (starts == null || ends == null || !ends.isAfter(starts)) {
        return false;
      }
      _store.add(id, {
        'id': id,
        'name': name,
        'startsAt': starts.toIso8601String(),
        'endsAt': ends.toIso8601String(),
        'seeds':
            _seedsOf(id) ?? [for (var i = 0; i < _hands; i++) _seeds.next()],
        'createdAt': _clock.now().toUtc().toIso8601String(),
      });
      return true;
    }
    return false;
  }

  /// The hands already dealt to tournament [id], or null if it is new.
  List<int>? _seedsOf(String id) {
    for (final r in _store.all()) {
      if (r case {
        'id': final String known,
        'seeds': final List<Object?> seeds,
      } when known == id) {
        return seeds.cast<int>().toList();
      }
    }
    return null;
  }

  @override
  TournamentDto? current() {
    final now = _clock.now().toUtc();
    TournamentDto? latest;
    for (final r in _store.all()) {
      if (r case {
        'id': final String id,
        'name': final String name,
        'startsAt': final String startsAt,
        'endsAt': final String endsAt,
        'seeds': final List<Object?> seeds,
      } when !DateTime.parse(startsAt).isAfter(now)) {
        if (latest == null || startsAt.compareTo(latest.startsAt) >= 0) {
          latest = TournamentDto(
            id: id,
            name: name,
            startsAt: startsAt,
            endsAt: endsAt,
            seeds: seeds.cast<int>(),
          );
        }
      }
    }
    return latest;
  }
}
