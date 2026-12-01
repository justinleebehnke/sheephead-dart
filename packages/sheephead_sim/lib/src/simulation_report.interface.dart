import 'package:sheephead_engine/sheephead_engine.dart';

abstract interface class ISimulationReport {
  /// A table of each AI kind's results, ready to print.
  String format(SimulationResultDto result);
}
