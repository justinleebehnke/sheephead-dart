import 'package:sheephead_engine/sheephead_engine.dart';

import 'simulation_options_parser.interface.dart';

const simulationUsage = '''
Usage: simulate [options]

  --games <n>      Whole games to play (default 1000)
  --seed <n>       Seed for every shuffle and random choice (default 1)
  --rounds <n>     Rounds per game (default 4)
  --seats <list>   One AI per seat, comma-separated: rules, random or passive
                   (default rules,random,random,random). Seats rotate each game.
  --no-steal       Play with steal-the-blind switched off''';

class SimulationOptionsParser implements ISimulationOptionsParser {
  const SimulationOptionsParser();

  @override
  ParsedSimulation parse(List<String> arguments) {
    var games = 1000;
    var seed = 1;
    var rounds = 4;
    var isStealEnabled = true;
    var seats = const [
      AiKind.rules,
      AiKind.random,
      AiKind.random,
      AiKind.random,
    ];

    for (var i = 0; i < arguments.length; i++) {
      final flag = arguments[i];
      if (flag == '--no-steal') {
        isStealEnabled = false;
        continue;
      }
      if (!const ['--games', '--seed', '--rounds', '--seats'].contains(flag)) {
        return InvalidSimulation('Unknown option "$flag".');
      }
      if (i + 1 >= arguments.length) {
        return InvalidSimulation('$flag needs a value.');
      }
      final value = arguments[++i];
      if (flag == '--seats') {
        final kinds = [
          for (final name in value.split(','))
            AiKind.values.where((k) => k.name == name.trim()).firstOrNull,
        ];
        if (kinds.length != 4 || kinds.contains(null)) {
          return const InvalidSimulation(
            '--seats needs four of: rules, random, passive.',
          );
        }
        seats = kinds.nonNulls.toList();
        continue;
      }
      final number = int.tryParse(value);
      if (number == null || (flag != '--seed' && number < 1)) {
        return InvalidSimulation('$flag must be a whole number above 0.');
      }
      switch (flag) {
        case '--games':
          games = number;
        case '--seed':
          seed = number;
        case '--rounds':
          rounds = number;
      }
    }

    return ValidSimulation(
      SimulationRequestDto(
        config: GameConfig.spitzer4(
          roundsPerGame: rounds,
          isStealTheBlindEnabled: isStealEnabled,
        ),
        seats: seats,
        games: games,
        seed: seed,
      ),
    );
  }
}
