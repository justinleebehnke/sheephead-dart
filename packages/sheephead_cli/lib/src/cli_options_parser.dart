import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_parser.interface.dart';
import 'cli_options.dto.dart';
import 'cli_options_parser.interface.dart';

const cliUsage = '''
Usage: sheephead [options]

  --seed <n>         Replay the same shuffles (default: a new game each time)
  --rounds <n>       Rounds to play; every player deals once a round (default 4)
  --opponents <ai>   rules (default), random or passive
  --plain            No screen clearing; print each screen below the last
  --deal "<cards>"   Stack the first deal: all cards in dealing order, e.g.
                     "QC 7D ..." — your six, then each opponent's, then the blind
  --help             Show this help''';

class CliOptionsParser implements ICliOptionsParser {
  const CliOptionsParser(this._cards);

  final ICardParser _cards;

  @override
  ParsedOptions parse(List<String> arguments, {required int defaultSeed}) {
    var seed = defaultSeed;
    var rounds = 4;
    var opponents = AiKind.rules;
    var isPlain = false;
    List<Card>? statedDeal;

    for (var i = 0; i < arguments.length; i++) {
      final flag = arguments[i];
      if (flag == '--help' || flag == '-h') return const HelpRequested();
      if (flag == '--plain') {
        isPlain = true;
        continue;
      }
      if (!const [
        '--seed',
        '--rounds',
        '--opponents',
        '--deal',
      ].contains(flag)) {
        return InvalidOptions('Unknown option "$flag".');
      }
      if (i + 1 >= arguments.length) {
        return InvalidOptions('$flag needs a value.');
      }
      final value = arguments[++i];
      switch (flag) {
        case '--seed':
          final parsed = int.tryParse(value);
          if (parsed == null) {
            return InvalidOptions('--seed must be a whole number.');
          }
          seed = parsed;
        case '--rounds':
          final parsed = int.tryParse(value);
          if (parsed == null || parsed < 1) {
            return InvalidOptions('--rounds must be a whole number above 0.');
          }
          rounds = parsed;
        case '--opponents':
          final kind = AiKind.values.where((k) => k.name == value).firstOrNull;
          if (kind == null) {
            return InvalidOptions(
              '--opponents must be one of: '
              '${AiKind.values.map((k) => k.name).join(', ')}.',
            );
          }
          opponents = kind;
        case '--deal':
          final cards = <Card>[];
          for (final text in value.split(RegExp(r'\s+'))) {
            if (text.isEmpty) continue;
            final card = _cards.parse(text);
            if (card == null) {
              return InvalidOptions('--deal: "$text" is not a card.');
            }
            cards.add(card);
          }
          statedDeal = cards;
      }
    }

    return ValidOptions(
      CliOptionsDto(
        seed: seed,
        rounds: rounds,
        opponents: opponents,
        isPlain: isPlain,
        statedDeal: statedDeal,
      ),
    );
  }
}
