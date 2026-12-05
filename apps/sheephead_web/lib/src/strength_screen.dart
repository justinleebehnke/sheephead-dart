import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_widget.dart';
import 'drill_result.dart';

String _label(Card card) => '${rankText(card.rank)}${suitText(card.suit)}';

/// C.2: tap the stronger of two cards. Every pair has an answer whatever
/// was led. The clock starts on the first answer.
class StrengthScreen extends StatefulWidget {
  const StrengthScreen({
    super.key,
    required this.title,
    required this.tip,
    required this.drill,
    required this.again,
    required this.rater,
    required this.limit,
    required this.onFinished,
  });

  final String title;

  /// The one thing this stage teaches, shown above the cards.
  final String tip;

  final IPairDrill drill;

  /// A fresh drill, for "Try again".
  final IPairDrill Function() again;
  final IStarRater rater;
  final Duration limit;
  final void Function(int stars) onFinished;

  @override
  State<StrengthScreen> createState() => _StrengthScreenState();
}

class _StrengthScreenState extends State<StrengthScreen> {
  late IPairDrill _drill = widget.drill;
  final _clock = Stopwatch();
  String? _feedback;
  bool _wasRight = true;
  int? _stars;

  void _answer(Card chosen, Card other) {
    if (_drill.current == null) return;
    _clock.start();
    final isRight = _drill.answer(chosen);
    setState(() {
      _wasRight = isRight;
      _feedback = isRight
          ? 'Right'
          : '${_label(other)} beats ${_label(chosen)}';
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
    final pair = _drill.current;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: pair == null
              ? DrillResult(
                  stars: _stars ?? 0,
                  mistakes: _drill.mistakes,
                  elapsed: _clock.elapsed,
                  limit: widget.limit,
                  onAgain: _restart,
                )
              : _question(context, pair.$1, pair.$2),
        ),
      ),
    );
  }

  Widget _question(BuildContext context, Card a, Card b) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          widget.tip,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          '${_drill.remaining} left · '
          '3 stars: no mistakes in ${widget.limit.inSeconds} s',
          style: theme.textTheme.bodySmall,
        ),
        const Spacer(),
        Text('Tap the stronger card', style: theme.textTheme.titleLarge),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = ((constraints.maxWidth - 32) / 2).clamp(60.0, 130.0);
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CardWidget(
                  a,
                  width: width,
                  isHintShown: false,
                  onTap: () => _answer(a, b),
                ),
                const SizedBox(width: 32),
                CardWidget(
                  b,
                  width: width,
                  isHintShown: false,
                  onTap: () => _answer(b, a),
                ),
              ],
            );
          },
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
      ],
    );
  }
}
