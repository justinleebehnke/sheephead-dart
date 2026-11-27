import 'package:sheephead_cli/sheephead_cli.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

void main() {
  group('CardParser', () {
    const parser = CardParser();

    test('reads rank then suit, in either case', () {
      expect(parser.parse('QC'), const Card(Suit.clubs, Rank.queen));
      expect(parser.parse('10h'), const Card(Suit.hearts, Rank.ten));
      expect(parser.parse('7D'), const Card(Suit.diamonds, Rank.seven));
    });

    test('rejects anything else', () {
      for (final text in ['', 'Q', '1C', 'QX', '11S']) {
        expect(parser.parse(text), isNull, reason: text);
      }
    });
  });

  group('CliOptionsParser', () {
    const parser = CliOptionsParser(CardParser());

    CliOptionsDto valid(List<String> args) =>
        (parser.parse(args, defaultSeed: 9) as ValidOptions).options;

    String invalid(List<String> args) =>
        (parser.parse(args, defaultSeed: 9) as InvalidOptions).message;

    test('defaults', () {
      final options = valid([]);
      expect(options.seed, 9);
      expect(options.rounds, 4);
      expect(options.opponents, AiKind.rules);
      expect(options.isPlain, isFalse);
      expect(options.statedDeal, isNull);
      expect(options.gameEnd, GameEndRule.endOnSchedule);
    });

    test('--leaster plays a passed-out hand as a Leaster', () {
      final options = valid(['--leaster']);
      expect(options.allPass, AllPassRule.leaster);
      expect(options.isLeasterTricklessWinAllowed, isFalse);
    });

    test('--leaster-trickless-win lets a player without a trick win', () {
      final options = valid(['--leaster', '--leaster-trickless-win']);
      expect(options.isLeasterTricklessWinAllowed, isTrue);
    });

    test('--all-pass chooses what happens when everyone passes', () {
      expect(valid(['--all-pass', 'redeal']).allPass, AllPassRule.redeal);
      expect(valid(['--all-pass', 'leaster']).allPass, AllPassRule.leaster);
      expect(invalid(['--all-pass', 'nope']), contains('--all-pass'));
    });

    test('the round-of-doubles triggers can be switched off', () {
      final options = valid(['--no-cut-doubles', '--no-tie-doubles']);
      expect(options.isRoundOfDoublesCutEnabled, isFalse);
      expect(options.isTiedHandRoundOfDoubles, isFalse);
      expect(valid([]).isRoundOfDoublesCutEnabled, isTrue);
      expect(valid([]).isTiedHandRoundOfDoubles, isTrue);
    });

    test('--play-out-doubles keeps dealing until no doubles remain', () {
      expect(valid(['--play-out-doubles']).gameEnd, GameEndRule.playOutDoubles);
    });

    test('reads every option', () {
      final options = valid([
        '--seed',
        '3',
        '--rounds',
        '2',
        '--opponents',
        'random',
        '--plain',
        '--deal',
        'QC  7d',
      ]);
      expect(options.seed, 3);
      expect(options.rounds, 2);
      expect(options.opponents, AiKind.random);
      expect(options.isPlain, isTrue);
      expect(options.statedDeal, const [
        Card(Suit.clubs, Rank.queen),
        Card(Suit.diamonds, Rank.seven),
      ]);
    });

    test('reads the online options', () {
      final options = valid([
        '--server',
        'http://example.com:8080',
        '--join',
        'abcd',
        '--name',
        ' Bob ',
        '--ai',
        '2',
      ]);
      expect(options.server, Uri.parse('http://example.com:8080'));
      expect(options.joinCode, 'ABCD');
      expect(options.name, 'Bob');
      expect(options.aiSeats, 2);
    });

    test('online defaults: a new table, no AI, called Player', () {
      final options = valid(['--server', 'http://localhost:8080']);
      expect(options.joinCode, isNull);
      expect(options.aiSeats, 0);
      expect(options.name, 'Player');
      expect(valid([]).server, isNull);
    });

    test('explains bad online options', () {
      expect(invalid(['--server', 'nonsense']), contains('URL'));
      expect(invalid(['--join', 'ABCD']), contains('--server'));
      expect(invalid(['--name', ' ']), contains('empty'));
      expect(invalid(['--ai', '4']), contains('0, 1, 2 or 3'));
      expect(
        invalid(['--server', 'http://h:1', '--deal', 'QC']),
        contains('--deal'),
      );
    });

    test('help', () {
      expect(parser.parse(['--help'], defaultSeed: 0), isA<HelpRequested>());
    });

    test('explains bad input', () {
      expect(invalid(['--nope']), contains('Unknown option'));
      expect(invalid(['--seed']), contains('needs a value'));
      expect(invalid(['--seed', 'x']), contains('whole number'));
      expect(invalid(['--rounds', '0']), contains('above 0'));
      expect(invalid(['--opponents', 'smart']), contains('rules'));
      expect(invalid(['--deal', 'QC ZZ']), contains('"ZZ"'));
    });
  });

  group('SimulationOptionsParser', () {
    const parser = SimulationOptionsParser();

    test('defaults', () {
      final request = (parser.parse([]) as ValidSimulation).request;
      expect(request.games, 1000);
      expect(request.seed, 1);
      expect(request.config.roundsPerGame, 4);
      expect(request.config.isStealTheBlindEnabled, isTrue);
      expect(request.seats, [
        AiKind.rules,
        AiKind.random,
        AiKind.random,
        AiKind.random,
      ]);
    });

    test('reads every option', () {
      final request =
          (parser.parse([
                    '--games',
                    '5',
                    '--seed',
                    '0',
                    '--rounds',
                    '2',
                    '--seats',
                    'rules,rules,passive,random',
                    '--no-steal',
                  ])
                  as ValidSimulation)
              .request;
      expect(request.games, 5);
      expect(request.seed, 0);
      expect(request.config.roundsPerGame, 2);
      expect(request.config.isStealTheBlindEnabled, isFalse);
      expect(request.seats, [
        AiKind.rules,
        AiKind.rules,
        AiKind.passive,
        AiKind.random,
      ]);
    });

    test('explains bad input', () {
      String message(List<String> args) =>
          (parser.parse(args) as InvalidSimulation).message;
      expect(message(['--x']), contains('Unknown'));
      expect(message(['--games']), contains('needs a value'));
      expect(message(['--games', '0']), contains('above 0'));
      expect(message(['--seats', 'rules,rules']), contains('four'));
    });
  });

  group('SimulationReport', () {
    test('lists each kind with points per game and win rate', () {
      final text = const SimulationReport().format(
        const SimulationResultDto(
          games: 10,
          standings: [
            KindStandingDto(
              kind: AiKind.rules,
              seatsPlayed: 10,
              totalPoints: 25,
              gamesWon: 7,
            ),
            KindStandingDto(
              kind: AiKind.random,
              seatsPlayed: 30,
              totalPoints: -25,
              gamesWon: 3,
            ),
          ],
        ),
      );
      expect(text, contains('10 games'));
      expect(text, contains('rules'));
      expect(text, contains('+2.50'));
      expect(text, contains('70.0%'));
      expect(text, contains('-0.83'));
    });
  });

  group('StatedDealShuffler', () {
    final deck = DeckComposition.spitzer().cards;

    test('returns the stated order once, then really shuffles', () {
      final stated = deck.reversed.toList();
      final fallback = _FakeShuffler();
      final shuffler = StatedDealShuffler(stated, fallback);

      expect(shuffler.shuffle(deck), stated);
      expect(fallback.calls, 0);
      shuffler.shuffle(deck);
      expect(fallback.calls, 1);
    });

    test('refuses a stated deal that is not the whole deck', () {
      final shuffler = StatedDealShuffler(
        deck.take(25).toList(),
        _FakeShuffler(),
      );
      expect(() => shuffler.shuffle(deck), throwsArgumentError);
    });
  });
}

class _FakeShuffler implements IShuffler {
  int calls = 0;

  @override
  List<T> shuffle<T>(List<T> items) {
    calls++;
    return items;
  }
}
