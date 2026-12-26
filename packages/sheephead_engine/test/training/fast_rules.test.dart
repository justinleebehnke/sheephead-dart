import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

final _config = GameConfig.spitzer4();
final _rules = FastRules(_config, TrumpEvaluator(_config.trumpOrder));

List<Card> _hand(String labels) => [
  for (final l in labels.split(' '))
    _config.deckComposition.cards.firstWhere((c) => c.label == l),
];

List<bool> _picks(String labels) => [
  for (var seat = 0; seat < 4; seat++) _rules.isPick(seat, _hand(labels)),
];

void main() {
  test('four trump pick from any seat', () {
    expect(_picks('Q♥ J♣ 10♦ 9♦ A♣ K♠'), [true, true, true, true]);
  });

  test('three trump pick only third or as the dealer', () {
    expect(_picks('Q♥ J♣ 10♦ A♣ K♠ 9♠'), [false, false, true, true]);
  });

  test('two trump never pick', () {
    expect(_picks('Q♣ 7♦ A♣ A♠ A♥ 10♣'), [false, false, false, false]);
  });

  test('with the J♦, four others pick only as the dealer', () {
    expect(_picks('J♦ Q♠ J♥ A♦ 9♦ A♠'), [false, false, false, true]);
  });

  test('with the J♦, five others pick from any seat', () {
    expect(_picks('J♦ Q♠ J♥ A♦ 9♦ 10♦'), [true, true, true, true]);
  });

  test('with the J♦, two others never pick', () {
    expect(_picks('J♦ Q♠ J♥ A♣ K♣ A♠'), [false, false, false, false]);
  });

  test('six trump with the Q♣ go alone', () {
    expect(_rules.isAlone(_hand('Q♣ Q♠ J♣ J♥ A♦ 9♦')), isTrue);
  });

  test('six trump without the Q♣ do not go alone', () {
    expect(_rules.isAlone(_hand('7♦ Q♠ J♣ J♥ A♦ 9♦')), isFalse);
  });

  test('five trump with the Q♣ do not go alone', () {
    expect(_rules.isAlone(_hand('Q♣ Q♠ J♣ J♥ A♦ A♣')), isFalse);
  });
}
