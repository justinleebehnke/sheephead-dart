import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'clock.interface.dart';
import 'game_archive.interface.dart';
import 'record_store.interface.dart';
import 'token_source.interface.dart';

class GameArchiveDesk implements IGameArchive {
  GameArchiveDesk(this._store, this._ids, this._clock, {String? adminToken})
    : _adminToken = adminToken;

  final IRecordStore _store;
  final ITokenSource _ids;
  final IClock _clock;

  /// The maintainer's secret; with none set, the archive can't be read here.
  final String? _adminToken;

  @override
  void archive(Map<String, Object?> game) {
    final at = _clock.now().toUtc();
    _store.add('${game['code']}-${at.millisecondsSinceEpoch}-${_ids.token()}', {
      ...game,
      'archivedAt': at.toIso8601String(),
      'version': sheepheadVersion,
    });
  }

  @override
  List<Map<String, Object?>>? games(String token) {
    final admin = _adminToken;
    if (admin == null || admin.isEmpty || token != admin) return null;
    return _store.all();
  }
}
