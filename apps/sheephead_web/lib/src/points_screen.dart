import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_widget.dart';
import 'drill_result.dart';

String _label(Card card) => '${rankText(card.rank)}${suitText(card.suit)}';

/// The trick for remembering what a rank is worth.
String pointsMemoryAid(Rank rank) => switch (rank) {
  Rank.ace => 'An A is two 1s that fell onto each other: 11.',
  Rank.ten => 'A ten is worth ten.',
  Rank.king => 'Sharpen the ends of a K and it has 4 points.',
  Rank.queen => 'A Q shares the double E of thrEE: 3.',
  Rank.jack => 'Sharpen the ends of a J and it has 2 points.',
  Rank.nine ||
  Rank.eight ||
  Rank.seven => '9, 8 and 7: single digits, single zero.',
};

/// C.5: value each card of the deck. The clock starts on the first answer;
/// a wrong value shows the memory aid and moves on.
class PointsScreen extends StatefulWidget {
  const PointsScreen({
    super.key,
    required this.drill,
    required this.again,
    required this.rater,
    required this.limit,
    required this.onFinished,
  });

  final IPointsDrill drill;

  /// A fresh drill, for "Try again".
  final IPointsDrill Function() again;
  final IStarRater rater;
  final Duration limit;
  final void Function(int stars) onFinished;

  @override
  State<PointsScreen> createState() => _PointsScreenState();
}

class _PointsScreenState extends State<PointsScreen> {
  late IPointsDrill _drill = widget.drill;
  final _clock = Stopwatch();
  String? _feedback;
  bool _wasRight = true;
  int? _stars;

  static const _values = [11, 10, 4, 3, 2, 0];

  void _answer(int points) {
    final card = _drill.current;
    if (card == null) return;
    _clock.start();
    final isRight = _drill.answer(points);
    final isSeven = card == const Card(Suit.diamonds, Rank.seven);
    setState(() {
      _wasRight = isRight;
      _feedback = isRight
          ? (isSeven
                ? 'Right! The second-strongest card is worth nothing.'
                : 'Right')
          : '${_label(card)}: ${pointsMemoryAid(card.rank)}'
                '${isSeven ? ' Strength is not points!' : ''}';
      if (_drill.current == null) {
        _clock.stop();
        _stars = widget.rater.stars(
          mistakes: _drill.mistakes,
          elapsed: _clock.elapsed,
        );
        widget.onFinished(_stars!);
      }
    });
  }

  void _restart() => setState(() {
    _drill = widget.again();
    _clock.reset();
    _feedback = null;
    _wasRight = true;
    _stars = null;
  });

  @override
  Widget build(BuildContext context) {
    final card = _drill.current;
    return Scaffold(
      appBar: AppBar(title: const Text('Points')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: card == null
              ? DrillResult(
                  stars: _stars ?? 0,
                  mistakes: _drill.mistakes,
                  elapsed: _clock.elapsed,
                  limit: widget.limit,
                  onAgain: _restart,
                  perfect:
                      'Perfect! There are 120 points in the deck.\n'
                      'The picker needs 61 to win.',
                )
              : _question(context, card),
        ),
      ),
    );
  }

  Widget _question(BuildContext context, Card card) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          'A 11 · 10 10 · K 4 · Q 3 · J 2\nEverything else 0.',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          '${_drill.remaining} cards left · '
          '3 stars: no mistakes in ${widget.limit.inSeconds} s',
          style: theme.textTheme.bodySmall,
        ),
        Expanded(
          // Scales down to fit a short screen; never scrolls.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: CardWidget(card, width: 140, isHintShown: false),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Text(
            _feedback ?? '',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: _wasRight ? Colors.green.shade700 : Colors.red.shade700,
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final row in [_values.sublist(0, 3), _values.sublist(3)])
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                for (final points in row)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: SizedBox(
                        height: 56,
                        child: FilledButton.tonal(
                          onPressed: () => _answer(points),
                          child: Text(
                            '$points',
                            style: const TextStyle(fontSize: 22),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
