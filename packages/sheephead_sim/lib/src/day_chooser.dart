import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'day_chooser.interface.dart';
import 'hand_analysis.dto.dart';
import 'hand_oracle.interface.dart';

/// Picks a day of hands where decisions matter: across players of
/// different strengths, better play scores better. Each hand's skill gap
/// is how far the weaker of the two strong players (the rules AI and the
/// strongest) beats the novice's average. A hand is worth playing when
/// the gap is at least [_minGap] and at least half the novices' spread,
/// so skill outweighs luck; of those, the biggest gap wins. A hand's score
/// may be a loss: saving points in a losing hand is skill too. The day
/// holds at least one losing and one winning hand when there are such
/// hands worth playing. Each seed is played from seat `seed % 4`, so it is
/// analysed only once.
class DayChooser implements IDayChooser {
  const DayChooser(this._oracle, {required this.aiVersion});

  final IHandOracle _oracle;

  /// The AI the oracle plays against, named in the day file.
  final String aiVersion;

  static const _seats = 4;
  static const _minGap = 2;

  @override
  DailyDayDto choose(String date, int firstSeed, int count) {
    // For each seat, the best hand of all, and the best losing and winning
    // hands worth playing.
    final best = <int, (int, HandAnalysisDto)>{};
    final losing = <int, (int, HandAnalysisDto)>{};
    final winning = <int, (int, HandAnalysisDto)>{};
    void keep(
      Map<int, (int, HandAnalysisDto)> kept,
      int seed,
      HandAnalysisDto h,
    ) {
      final seat = seed % _seats;
      final old = kept[seat];
      if (old == null || _isBetter(h, old.$2)) kept[seat] = (seed, h);
    }

    for (var seed = firstSeed; seed < firstSeed + count; seed++) {
      final hand = _oracle.analyse(seed, seed % _seats);
      keep(best, seed, hand);
      if (_isWorthPlaying(hand) && _isLoss(hand)) keep(losing, seed, hand);
      if (_isWorthPlaying(hand) && _isWin(hand)) keep(winning, seed, hand);
    }
    final day = Map.of(best);
    _ensure(day, losing, _isLoss);
    _ensure(day, winning, _isWin);
    return DailyDayDto(
      date: date,
      aiVersion: aiVersion,
      hands: [
        for (var seat = 0; seat < _seats; seat++)
          if (day[seat] case (final seed, final hand))
            DailyHandDto(
              seed: seed,
              seat: seat,
              best: hand.best,
              ai: hand.ai,
              novice: hand.novice,
            ),
      ],
    );
  }

  /// Unless [day] already has a hand that [is_], swaps in the [options]
  /// hand with the biggest gap, from a seat whose own hand is not the only
  /// one of the other kind.
  static void _ensure(
    Map<int, (int, HandAnalysisDto)> day,
    Map<int, (int, HandAnalysisDto)> options,
    bool Function(HandAnalysisDto) is_,
  ) {
    if (day.values.any((d) => is_(d.$2))) return;
    final seats = options.keys.toList()
      ..sort((a, b) => _gap(options[b]!.$2).compareTo(_gap(options[a]!.$2)));
    for (final seat in seats) {
      final others = {...day}..remove(seat);
      final kindsLeft = others.values.map((d) => d.$2);
      final current = day[seat]!.$2;
      final isNeeded =
          (_isLoss(current) && !kindsLeft.any(_isLoss)) ||
          (_isWin(current) && !kindsLeft.any(_isWin));
      if (isNeeded) continue;
      day[seat] = options[seat]!;
      return;
    }
  }

  static double _gap(HandAnalysisDto h) =>
      (h.ai < h.strong ? h.ai : h.strong) - h.novice;

  static bool _isWorthPlaying(HandAnalysisDto h) =>
      _gap(h) >= _minGap && _gap(h) >= h.noviceSpread / 2;

  static bool _isLoss(HandAnalysisDto h) => h.ai < 0 && h.strong < 0;

  static bool _isWin(HandAnalysisDto h) => h.ai > 0 && h.strong > 0;

  static bool _isBetter(HandAnalysisDto hand, HandAnalysisDto kept) {
    final worth = _isWorthPlaying(hand);
    if (worth != _isWorthPlaying(kept)) return worth;
    return _gap(hand) > _gap(kept);
  }
}
