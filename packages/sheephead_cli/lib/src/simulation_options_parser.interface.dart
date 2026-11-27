import 'package:sheephead_engine/sheephead_engine.dart';

sealed class ParsedSimulation {
  const ParsedSimulation();
}

final class ValidSimulation extends ParsedSimulation {
  const ValidSimulation(this.request);
  final SimulationRequestDto request;
}

final class InvalidSimulation extends ParsedSimulation {
  const InvalidSimulation(this.message);
  final String message;
}

abstract interface class ISimulationOptionsParser {
  ParsedSimulation parse(List<String> arguments);
}
