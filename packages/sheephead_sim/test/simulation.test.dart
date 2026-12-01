import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_sim/sheephead_sim.dart';
import 'package:test/test.dart';

void main() {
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
}
