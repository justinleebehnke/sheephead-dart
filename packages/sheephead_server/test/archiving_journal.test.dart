import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeJournal implements ITableJournal {
  bool discarded = false;
  @override
  bool isArchived = false;
  @override
  Map<String, Object?> get forStudy => {'code': 'ABCD'};
  @override
  void markArchived() => isArchived = true;
  @override
  void discard() => discarded = true;
  @override
  void recordJoin(int seat, String name, String token) {}
  @override
  void recordCommand(int seat, CommandDto command) {}
  @override
  void recordAi(int seat, AiKind kind) {}
  @override
  void recordAutopilot(int seat, {required bool isOn}) {}
}

class _FakeArchive implements IGameArchive {
  final kept = <Map<String, Object?>>[];
  @override
  void archive(Map<String, Object?> game) => kept.add(game);
  @override
  List<Map<String, Object?>>? games(String token) => kept;
}

class _FakeLog implements IMoveLog {
  @override
  List<Map<String, Object?>> moves = [];
}

class _FakeTable implements IGameSession {
  PhaseViewDto phase = const PickPhaseViewDto();
  @override
  PlayerViewDto spectatorView() => PlayerViewDto(
    id: const PlayerId(0),
    hand: const [],
    opponents: const [],
    isMyTurnToAct: false,
    phase: phase,
  );
  @override
  void addObserver(IGameObserver observer) {}
  @override
  void removeObserver(IGameObserver observer) {}
  @override
  PlayerViewDto viewFor(PlayerId id) => spectatorView();
  @override
  CommandResultDto submit(CommandDto command) => const Accepted();
}

const _ended = GameResultPhaseViewDto(
  standings: [
    PlayerScore(id: PlayerId(0), handPoints: 0, runningTotal: 6),
    PlayerScore(id: PlayerId(1), handPoints: 0, runningTotal: -6),
  ],
);

void main() {
  late _FakeJournal inner;
  late _FakeArchive archive;
  late _FakeLog log;
  late _FakeTable table;
  late ArchivingJournal journal;

  setUp(() {
    inner = _FakeJournal();
    archive = _FakeArchive();
    log = _FakeLog()
      ..moves = [
        {'seat': 1, 'command': 'pick'},
      ];
    table = _FakeTable();
    journal = ArchivingJournal(inner, archive, log, table);
  });

  test('nothing is archived while the game goes on', () {
    // When
    journal.onChanged();

    // Then
    expect(archive.kept, isEmpty);
  });

  test('a finished game is archived once, with every move and how it '
      'ended', () {
    // Given
    table.phase = _ended;

    // When
    journal.onChanged();
    journal.onChanged();

    // Then
    expect(archive.kept, [
      {
        'code': 'ABCD',
        'isFinished': true,
        'moves': [
          {'seat': 1, 'command': 'pick'},
        ],
        'standings': [
          {'seat': 0, 'total': 6},
          {'seat': 1, 'total': -6},
        ],
      },
    ]);
    expect(inner.isArchived, isTrue);
  });

  test('a table dropped unfinished keeps what was played', () {
    // When
    journal.discard();

    // Then
    expect(archive.kept.single['isFinished'], isFalse);
    expect(archive.kept.single['standings'], isEmpty);
    expect(inner.discarded, isTrue);
  });

  test('a table dropped before anyone moved keeps nothing', () {
    // Given
    log.moves = [];

    // When
    journal.discard();

    // Then
    expect(archive.kept, isEmpty);
    expect(inner.discarded, isTrue);
  });

  test('a game already archived, before a restart, is not archived again', () {
    // Given
    inner.isArchived = true;
    table.phase = _ended;

    // When
    journal.onChanged();
    journal.discard();

    // Then
    expect(archive.kept, isEmpty);
  });
}
