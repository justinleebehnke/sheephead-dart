import 'package:sheephead_protocol/sheephead_protocol.dart';

/// Looks for a decision worth a human's review in one stand-alone hand.
abstract interface class IScenarioFinder {
  /// The hand dealt from [seed], played from seat `seed % 4`: its best
  /// single change of the AI's decisions, or null if none gains enough.
  ScenarioDto? find(int seed);
}
