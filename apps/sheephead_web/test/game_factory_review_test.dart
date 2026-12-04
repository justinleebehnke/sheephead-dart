import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/scenario_review.dto.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';

class _NoSeats implements ISeatStore {
  @override
  String? tokenFor(String code) => null;
  @override
  void remember(String code, String token) {}
}

// A review is played offline: the server is never reached.
final _games = GameFactory(Uri.parse('http://unused.invalid'), _NoSeats());

void main() {
  test('a review is the scenario\'s deal from its seat, waiting for the '
      'reviewer at its decision, with no helps', () async {
    // Given: seed 104 from seat 1, where the AI passes first
    const ticket = ScenarioTicketDto(
      seed: 104,
      seat: 1,
      decision: 0,
      aiChoice: PassCommandDto(PlayerId(1)),
    );

    // When
    final review = _games.review(ticket);
    addTearDown(review.controller.dispose);

    // Then
    expect(review.controller.view.id, const PlayerId(1));
    expect(review.controller.view.isMyTurnToAct, isTrue);
    expect(review.controller.isReview, isTrue);
  });

  test('the reviewer\'s choice at the decision is caught', () async {
    // Given
    const ticket = ScenarioTicketDto(
      seed: 104,
      seat: 1,
      decision: 0,
      aiChoice: PassCommandDto(PlayerId(1)),
    );
    final review = _games.review(ticket);
    addTearDown(review.controller.dispose);

    // When
    await review.controller.act(const PickCommandDto(PlayerId(1)));

    // Then
    expect(await review.decided, isA<PickCommandDto>());
  });
}
