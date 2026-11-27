import 'package:sheephead_engine/sheephead_engine.dart';

import 'cli_factory.dart';
import 'cli_options.dto.dart';
import 'terminal.dart';

/// The composition root: builds a table, connects it to [input] and
/// [output], and starts play. It holds no logic of its own — everything it
/// does is wiring, proven by the end-to-end tests.
void runSheephead(
  CliOptionsDto options, {
  required Stream<String> input,
  required void Function(String) output,
}) {
  final table = const CliFactory(
    EngineFactory(),
    AiFactory(),
  ).createTable(options);
  Terminal(table.presenter, output: output, input: input);
  // The presenter is listening now. Prompt the opponents so any of them due
  // to act on the opening deal does so; the game then runs on its own until
  // it needs the human.
  for (final opponent in table.opponents) {
    opponent.onChanged();
  }
}
