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
  --all-pass <rule>  When everyone passes: doubles (default; redeal as a
                     doubles hand), leaster (play it, fewest points wins) or
                     redeal (scrap it; it doesn't count as a hand)
  --leaster          Short for --all-pass leaster
  --leaster-trickless-win
                     In a Leaster, a player without a trick can win too
  --no-cut-doubles   A K♦ cut does not start a round of doubles
  --no-tie-doubles   A 60/60 hand does not start a round of doubles
  --play-out-doubles After the last round, keep dealing until no doubles
                     hands remain (a passed-out last hand is redealt)
  --deal "<cards>"   Stack the first deal: all cards in dealing order, e.g.
                     "QC 7D ..." — your six, then each opponent's, then the blind

  Online (against a server started with `dart run sheephead_server:server`):
  --server <url>     Play on this server, e.g. http://localhost:8080
  --join <code>      Join a friend's table; without it you open a new one
  --name <name>      The name others see (default Player)
  --ai <n>           Opening a table: seats for AI opponents, 0-3 (default 0)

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
    var gameEnd = GameEndRule.endOnSchedule;
    var allPass = AllPassRule.doubles;
    var isTricklessWin = false;
    var isCutDoubles = true;
    var isTieDoubles = true;
    List<Card>? statedDeal;
    Uri? server;
    String? joinCode;
    var name = 'Player';
    var aiSeats = 0;

    for (var i = 0; i < arguments.length; i++) {
      final flag = arguments[i];
      if (flag == '--help' || flag == '-h') return const HelpRequested();
      if (flag == '--plain') {
        isPlain = true;
        continue;
      }
      if (flag == '--leaster') {
        allPass = AllPassRule.leaster;
        continue;
      }
      if (flag == '--leaster-trickless-win') {
        isTricklessWin = true;
        continue;
      }
      if (flag == '--no-cut-doubles') {
        isCutDoubles = false;
        continue;
      }
      if (flag == '--no-tie-doubles') {
        isTieDoubles = false;
        continue;
      }
      if (flag == '--play-out-doubles') {
        gameEnd = GameEndRule.playOutDoubles;
        continue;
      }
      if (!const [
        '--seed',
        '--rounds',
        '--opponents',
        '--deal',
        '--server',
        '--join',
        '--name',
        '--ai',
        '--all-pass',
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
        case '--all-pass':
          final rule = AllPassRule.values
              .where((r) => r.name == value)
              .firstOrNull;
          if (rule == null) {
            return InvalidOptions(
              '--all-pass must be one of: '
              '${AllPassRule.values.map((r) => r.name).join(', ')}.',
            );
          }
          allPass = rule;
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
        case '--server':
          final uri = Uri.tryParse(value);
          if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
            return InvalidOptions(
              '--server must be a URL like http://host:8080.',
            );
          }
          server = uri;
        case '--join':
          joinCode = value.toUpperCase();
        case '--name':
          if (value.trim().isEmpty) {
            return InvalidOptions('--name cannot be empty.');
          }
          name = value.trim();
        case '--ai':
          final parsed = int.tryParse(value);
          if (parsed == null || parsed < 0 || parsed > 3) {
            return InvalidOptions('--ai must be 0, 1, 2 or 3.');
          }
          aiSeats = parsed;
      }
    }

    if (joinCode != null && server == null) {
      return const InvalidOptions('--join needs --server.');
    }
    if (server != null && statedDeal != null) {
      return const InvalidOptions(
        '--deal only works for a game in this process.',
      );
    }
    return ValidOptions(
      CliOptionsDto(
        seed: seed,
        rounds: rounds,
        opponents: opponents,
        isPlain: isPlain,
        statedDeal: statedDeal,
        server: server,
        joinCode: joinCode,
        name: name,
        aiSeats: aiSeats,
        gameEnd: gameEnd,
        allPass: allPass,
        isLeasterTricklessWinAllowed: isTricklessWin,
        isRoundOfDoublesCutEnabled: isCutDoubles,
        isTiedHandRoundOfDoubles: isTieDoubles,
      ),
    );
  }
}
