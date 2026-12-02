import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

/// Replays an archived game through the engine from its seed and moves
/// alone, and returns each seat's final total. Null if a move is refused,
/// which would mean the archive does not describe the game.
Map<int, int>? replayStandings(Map<String, Object?> game) {
  const codec = ProtocolCodec();
  const engines = EngineFactory();
  final r = game['request']! as Map<String, Object?>;
  final config = GameConfig.spitzer4(
    roundsPerGame: r['rounds']! as int,
    gameEnd: GameEndRule.values.byName(r['gameEnd']! as String),
    allPass: AllPassRule.values.byName(r['allPass']! as String),
    isLeasterTricklessWinAllowed: r['leasterTricklessWin']! as bool,
    isRoundOfDoublesCutEnabled: r['cutDoubles']! as bool,
    isTiedHandRoundOfDoubles: r['tiedHandDoubles']! as bool,
    isPartnerOddsShown: r['partnerOdds']! as bool,
    isLastTrickAutoPlayed: r['autoLastTrick']! as bool,
    isAutoLayDown: r['autoLayDown']! as bool,
    isFaceUp: r['faceUp']! as bool,
    seatCount: r['seats']! as int,
    isCountingAidAllowed: r['countingAids']! as bool,
  );
  final session = engines.createSession(
    config,
    engines.createShuffler(r['seed']! as int),
  );
  for (final move in game['moves']! as List) {
    final m = move as Map<String, Object?>;
    final command = codec.decodeCommand(
      m['command'],
      PlayerId(m['seat']! as int),
    );
    if (command == null || session.submit(command) is! Accepted) return null;
  }
  final phase = session.spectatorView().phase;
  if (phase is! GameResultPhaseViewDto) return null;
  return {for (final s in phase.standings) s.id.value: s.runningTotal};
}
