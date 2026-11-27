import 'package:sheephead_engine/sheephead_engine.dart';

import 'simulation_report.interface.dart';

class SimulationReport implements ISimulationReport {
  const SimulationReport();

  @override
  String format(SimulationResultDto result) {
    final buffer = StringBuffer()
      ..writeln('${result.games} games')
      ..writeln()
      ..writeln('AI        seats    points/game    won');
    for (final standing in result.standings) {
      final average = standing.seatsPlayed == 0
          ? 0.0
          : standing.totalPoints / standing.seatsPlayed;
      final winRate = standing.seatsPlayed == 0
          ? 0.0
          : 100 * standing.gamesWon / standing.seatsPlayed;
      buffer.writeln(
        '${standing.kind.name.padRight(8)}'
        '${standing.seatsPlayed.toString().padLeft(7)}'
        '${_signed(average).padLeft(15)}'
        '${'${winRate.toStringAsFixed(1)}%'.padLeft(7)}',
      );
    }
    return buffer.toString();
  }

  String _signed(double value) {
    final text = value.toStringAsFixed(2);
    return value > 0 ? '+$text' : text;
  }
}
