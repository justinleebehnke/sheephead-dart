import 'package:sheephead_engine/sheephead_engine.dart';

import 'game_phase.interface.dart';

abstract interface class IGamePhaseFactory {
  /// The screen that presents [view] and interprets input for it.
  IGamePhase create(PlayerViewDto view);
}
