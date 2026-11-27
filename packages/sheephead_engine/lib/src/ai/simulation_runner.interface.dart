import 'simulation.dto.dart';

abstract interface class ISimulationRunner {
  /// Plays whole games headlessly, every seat an AI, and tallies each AI
  /// kind's results. The same request always produces the same result.
  SimulationResultDto run(SimulationRequestDto request);
}
