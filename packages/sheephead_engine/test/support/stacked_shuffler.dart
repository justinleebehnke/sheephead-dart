import 'package:sheephead_engine/sheephead_engine.dart';

import 'cards.dart';

/// Deals the stated hands instead of shuffling. Each entry of [deals] is one
/// deal, written as the seats' hands in order followed by the blind; the last
/// entry repeats once the list runs out.
class StackedShuffler implements IShuffler {
  StackedShuffler(this.deals);

  final List<String> deals;
  int shuffles = 0;

  @override
  List<T> shuffle<T>(List<T> items) {
    final index = shuffles < deals.length ? shuffles : deals.length - 1;
    shuffles++;
    return cards(deals[index]).cast<T>();
  }
}

/// Seat 0 deals, so seat 1 is first to pick and leads the first trick.
/// Seat 1 holds the top trump; seat 2 holds the J♦.
const strongSeatOneDeal =
    '9C KC 9S KS 9H KH '
    'QC 7D QS QH AC AS '
    'JD QD JC 10C 10S 10H '
    'JS JH AD 10D KD AH '
    '9D 8D';

/// As [strongSeatOneDeal], but seat 0's last card — the cut when seat 0
/// deals — is the K♦.
const kingCutDeal =
    '9C KC 9S KS 9H KD '
    'QC 7D QS QH AC AS '
    'JD QD JC 10C 10S 10H '
    'JS JH AD 10D KH AH '
    '9D 8D';
