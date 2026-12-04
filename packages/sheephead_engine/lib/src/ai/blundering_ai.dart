import 'dart:math';

import '../command.dto.dart';
import '../player_view.dto.dart';
import 'sheephead_ai.interface.dart';

/// A weaker player: decides as [_good] does, except that a share of its
/// decisions, [rate] of them, are left to [_blunder] instead.
class BlunderingAi implements ISheepheadAi {
  const BlunderingAi(
    this._good,
    this._blunder,
    this._random, {
    required this.rate,
  });

  final ISheepheadAi _good;
  final ISheepheadAi _blunder;
  final Random _random;

  /// The chance that any one decision is a blunder, from 0 to 1.
  final double rate;

  ISheepheadAi get _decider => _random.nextDouble() < rate ? _blunder : _good;

  @override
  CommandDto decidePick(PlayerViewDto view) => _decider.decidePick(view);

  @override
  CommandDto decideBury(PlayerViewDto view) => _decider.decideBury(view);

  @override
  CommandDto declareSteal(PlayerViewDto view) => _decider.declareSteal(view);

  @override
  CommandDto decidePlay(PlayerViewDto view) => _decider.decidePlay(view);
}
