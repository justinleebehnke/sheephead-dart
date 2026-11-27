import 'package:sheephead_cli/sheephead_cli.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

void main() {
  final phase = LeasterResultPhase();

  PlayerViewDto makeView({PlayerId? winnerId}) => PlayerViewDto(
    id: const PlayerId(0),
    hand: const [],
    opponents: const [
      SeatedPlayer(
        id: PlayerId(1),
        seat: RelativeSeat.left,
        isPassed: true,
        isDealer: false,
        isPicker: false,
        isGoingAlone: false,
      ),
      SeatedPlayer(
        id: PlayerId(2),
        seat: RelativeSeat.across,
        isPassed: true,
        isDealer: false,
        isPicker: false,
        isGoingAlone: false,
      ),
      SeatedPlayer(
        id: PlayerId(3),
        seat: RelativeSeat.right,
        isPassed: true,
        isDealer: true,
        isPicker: false,
        isGoingAlone: false,
      ),
    ],
    isMyTurnToAct: false,
    phase: LeasterResultPhaseViewDto(
      results: [
        for (var seat = 0; seat < 4; seat++)
          PlayerScore(
            id: PlayerId(seat),
            handPoints: winnerId == null
                ? 0
                : seat == winnerId.value
                ? 3
                : -1,
            runningTotal: 0,
          ),
      ],
      blind: const [
        Card(Suit.diamonds, Rank.nine),
        Card(Suit.hearts, Rank.ace),
      ],
      winnerId: winnerId,
    ),
  );

  test('names the Leaster winner', () {
    final content = phase.buildContent(makeView(winnerId: const PlayerId(2)));

    expect(content, contains('Player 2 wins the Leaster'));
    expect(content, contains('+3 pts'));
  });

  test('says when the viewer won', () {
    final content = phase.buildContent(makeView(winnerId: const PlayerId(0)));

    expect(content, contains('You win the Leaster'));
  });

  test('a tie pays nobody', () {
    final content = phase.buildContent(makeView());

    expect(content, contains('Tied for fewest points: no payout.'));
  });

  test('shows what was in the blind', () {
    final content = phase.buildContent(makeView());

    expect(content, contains('The blind was 9♦ A♥'));
  });

  test('Enter moves on', () {
    expect(phase.interpret(''), isA<Advance>());
    expect(phase.interpret('x'), isA<Unrecognized>());
  });
}
