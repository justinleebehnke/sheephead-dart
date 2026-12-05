import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_widget.dart';
import 'drill_result.dart';

/// C.1: call each card of the deck trump or fail. The clock starts on the
/// first answer; a wrong call shows the right one and moves on.
class TrumpFailScreen extends StatefulWidget {
  const TrumpFailScreen({
    super.key,
    required this.drill,
    required this.rater,
    required this.limit,
    required this.onFinished,
    required this.again,
  });

  final ITrumpFailDrill drill;
  final IStarRater rater;

  /// The time limit for the third star, shown to the player.
  final Duration limit;

  /// Called once with the stars earned.
  final void Function(int stars) onFinished;

  /// A fresh drill, for "Try again".
  final ITrumpFailDrill Function() again;

  @override
  State<TrumpFailScreen> createState() => _TrumpFailScreenState();
}

class _TrumpFailScreenState extends State<TrumpFailScreen> {
  late ITrumpFailDrill _drill = widget.drill;
  final _clock = Stopwatch();
  String? _feedback;
  bool _wasRight = true;
  int? _stars;

  void _answer({required bool isTrump}) {
    final card = _drill.current;
    if (card == null) return;
    _clock.start();
    final isRight = _drill.answer(isTrump: isTrump);
    setState(() {
      _wasRight = isRight;
      _feedback = isRight
          ? 'Right'
          : '${rankText(card.rank)}${suitText(card.suit)} is '
                '${isTrump ? 'fail' : 'trump'}';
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
      appBar: AppBar(title: const Text('Trump or fail')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: card == null ? _done(context) : _question(context, card),
        ),
      ),
    );
  }

  Widget _question(BuildContext context, Card card) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          'Queens, jacks and diamonds are trump.\nEverything else is fail.',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          '${_drill.remaining} cards left · '
          '3 stars: no mistakes in ${widget.limit.inSeconds} s',
          style: theme.textTheme.bodySmall,
        ),
        Expanded(
          flex: 3,
          // Scales down to fit a short screen; never scrolls.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: CardWidget(card, width: 140, isHintShown: false),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 28,
          child: Text(
            _feedback ?? '',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _wasRight ? Colors.green.shade700 : Colors.red.shade700,
            ),
          ),
        ),
        const Spacer(),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 64,
                child: FilledButton(
                  onPressed: () => _answer(isTrump: true),
                  child: const Text('Trump', style: TextStyle(fontSize: 20)),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: SizedBox(
                height: 64,
                child: FilledButton.tonal(
                  onPressed: () => _answer(isTrump: false),
                  child: const Text('Fail', style: TextStyle(fontSize: 20)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _done(BuildContext context) => DrillResult(
    stars: _stars ?? 0,
    mistakes: _drill.mistakes,
    elapsed: _clock.elapsed,
    limit: widget.limit,
    onAgain: _restart,
    perfect: 'Perfect! You know your trump.',
  );
}
