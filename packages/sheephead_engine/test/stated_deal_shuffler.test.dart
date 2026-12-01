import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

void main() {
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
}

class _FakeShuffler implements IShuffler {
  int calls = 0;

  @override
  List<T> shuffle<T>(List<T> items) {
    calls++;
    return items;
  }
}
