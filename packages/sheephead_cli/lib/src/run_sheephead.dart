import 'package:sheephead_engine/sheephead_engine.dart';

import 'cli_factory.dart';
import 'cli_options.dto.dart';
import 'seat_store.interface.dart';
import 'terminal.dart';

/// The composition root: builds a table — in this process, or on a server —
/// connects it to [input] and [output], and starts play. It holds no logic of
/// its own; the end-to-end tests prove the wiring.
Future<void> runSheephead(
  CliOptionsDto options, {
  required Stream<String> input,
  required void Function(String) output,
  required ISeatStore seats,
}) async {
  final factory = CliFactory(const EngineFactory(), const AiFactory(), seats);
  if (options.server != null) {
    Terminal(await factory.createRemote(options), output: output, input: input);
    return;
  }
  final table = factory.createTable(options);
  Terminal(table.presenter, output: output, input: input);
  // The presenter is listening now. Prompt the opponents so any of them due
  // to act on the opening deal does so; the game then runs on its own until
  // it needs the human.
  for (final opponent in table.opponents) {
    opponent.onChanged();
  }
}
