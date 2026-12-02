import 'package:sheephead_engine/sheephead_engine.dart';

import 'game_archive.interface.dart';
import 'move_log.interface.dart';
import 'table_journal.interface.dart';

/// A table's journal that also archives the game for study: once, when the
/// game ends; or, if the table is dropped unfinished, with what was played.
class ArchivingJournal implements ITableJournal, IGameObserver {
  ArchivingJournal(this._inner, this._archive, this._log, this._table);

  final ITableJournal _inner;
  final IGameArchive _archive;
  final IMoveLog _log;
  final IGameSession _table;

  @override
  void onChanged() {
    if (_inner.isArchived) return;
    if (_table.spectatorView().phase case GameResultPhaseViewDto(
      :final standings,
    )) {
      _keep(isFinished: true, standings: standings);
    }
  }

  @override
  void discard() {
    if (!_inner.isArchived && _log.moves.isNotEmpty) {
      _keep(isFinished: false, standings: const []);
    }
    _inner.discard();
  }

  void _keep({required bool isFinished, required List<PlayerScore> standings}) {
    _archive.archive({
      ..._inner.forStudy,
      'isFinished': isFinished,
      'moves': _log.moves,
      'standings': [
        for (final s in standings)
          {'seat': s.id.value, 'total': s.runningTotal},
      ],
    });
    _inner.markArchived();
  }

  @override
  void recordJoin(int seat, String name, String token) =>
      _inner.recordJoin(seat, name, token);

  @override
  void recordCommand(int seat, CommandDto command) =>
      _inner.recordCommand(seat, command);

  @override
  void recordAi(int seat, AiKind kind) => _inner.recordAi(seat, kind);

  @override
  void recordAutopilot(int seat, {required bool isOn}) =>
      _inner.recordAutopilot(seat, isOn: isOn);

  @override
  Map<String, Object?> get forStudy => _inner.forStudy;

  @override
  bool get isArchived => _inner.isArchived;

  @override
  void markArchived() => _inner.markArchived();
}
