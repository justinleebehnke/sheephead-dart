import '../card.dart';
import '../card_play_rules.interface.dart';
import '../hand_sorter.interface.dart';
import '../shuffler.interface.dart';
import '../trick_play.dart';
import '../trick_resolver.interface.dart';
import 'hand_simulator.interface.dart';

class HandSimulator implements IHandSimulator {
  const HandSimulator(
    this._deck,
    this._rules,
    this._resolver,
    this._sorter,
    this._shuffler,
  );

  final List<Card> _deck;
  final ICardPlayRules _rules;
  final ITrickResolver _resolver;
  final IHandSorter _sorter;
  final IShuffler _shuffler;

  @override
  SimHand play({
    required int players,
    required int handSize,
    required int tricks,
    int leader = 0,
  }) {
    final cards = _shuffler.shuffle(_deck);
    final hands = [
      for (var s = 0; s < players; s++)
        cards.sublist(s * handSize, (s + 1) * handSize),
    ];
    final played = <SimTrick>[];
    var lead = leader;
    for (var t = 0; t < tricks; t++) {
      final trick = <TrickPlay>[];
      for (var i = 0; i < players; i++) {
        final seat = (lead + i) % players;
        final card = _shuffler
            .shuffle(_rules.legalCards(hands[seat], trick))
            .first;
        hands[seat] = [...hands[seat]]..remove(card);
        trick.add(TrickPlay(playerIndex: seat, card: card));
      }
      final winner = _resolver.winner(trick);
      played.add((
        leader: lead,
        cards: [for (final p in trick) p.card],
        winner: winner,
      ));
      lead = winner;
    }
    return (hands: [for (final h in hands) _sorter.sort(h)], tricks: played);
  }
}
