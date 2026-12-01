import 'dart:io';

import 'package:sheephead_sim/sheephead_sim.dart';
import 'package:sheephead_engine/sheephead_engine.dart';

/// Headless benchmark: every seat an AI, whole games, seeded.
void main(List<String> arguments) {
  switch (const SimulationOptionsParser().parse(arguments)) {
    case InvalidSimulation(:final message):
      stderr.writeln('$message\n\n$simulationUsage');
      exitCode = 64;
    case ValidSimulation(:final request):
      final result = const SimulationRunner(
        EngineFactory(),
        AiFactory(),
      ).run(request);
      stdout.write(const SimulationReport().format(result));
  }
}
