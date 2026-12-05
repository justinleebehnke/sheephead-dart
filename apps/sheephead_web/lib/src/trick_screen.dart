import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_widget.dart';
import 'drill_result.dart';

String _label(Card card) => '${rankText(card.rank)}${suitText(card.suit)}';

String _suitName(Suit suit) => switch (suit) {
  Suit.clubs => 'clubs',
  Suit.diamonds => 'diamonds',
  Suit.hearts => 'hearts',
  Suit.spades => 'spades',
};

/// Why the winner won, in a sentence.
String trickReasonText(TrickQuestion q) {
  final lead = q.cards.first;
  final suit = _suitName(lead.suit);
  final winner = _label(q.cards[q.winner]);
  return switch (q.reason) {
    TrickReason.nobodyFollowed =>
      'No one else played $suit or trump, so the ${_label(lead)} wins!',
    TrickReason.highestOfSuit =>
      'No trump was played: the highest $suit, the $winner, wins.',
    TrickReason.trumped =>
      'Trump beats fail: the highest trump, the $winner, wins.',
    TrickReason.trumpLed =>
      'Trump was led: the highest trump, the $winner, wins.',
  };
}

/// C.4: a finished trick, the lead marked; tap the card that won it.
class TrickScreen extends StatefulWidget {
  const TrickScreen({
    super.key,
    required this.drill,
    required this.again,
    required this.rater,
    required this.limit,
    required this.onFinished,
  });

  final ITrickDrill drill;

  /// A fresh drill, for "Try again".
  final ITrickDrill Function() again;
  final IStarRater rater;
  final Duration limit;
  final void Function(int stars) onFinished;

  @override
  State<TrickScreen> createState() => _TrickScreenState();
}

class _TrickScreenState extends State<TrickScreen> {
  late ITrickDrill _drill = widget.drill;
  final _clock = Stopwatch();
  TrickQuestion? _shown;

  /// After a wrong tap: the trick, kept on screen with its winner.
  TrickQuestion? _missed;
  bool _wasRight = false;
  Timer? _advance;
  int? _stars;

  @override
  void initState() {
    super.initState();
    _shown = _drill.current;
  }

  @override
  void dispose() {
    _advance?.cancel();
    super.dispose();
  }

  void _answer(int index) {
    final question = _shown;
    if (question == null) return;
    _clock.start();
    final isRight = _drill.answer(index);
    setState(() {
      _wasRight = isRight;
      _missed = isRight ? null : question;
    });
    if (isRight) {
      _advance = Timer(const Duration(milliseconds: 500), _next);
    }
  }

  void _next() {
    if (!mounted) return;
    setState(() {
      _missed = null;
      _wasRight = false;
      _shown = _drill.current;
      if (_shown == null && _stars == null) {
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
    _missed = null;
    _wasRight = false;
    _stars = null;
    _shown = _drill.current;
  });

  @override
  Widget build(BuildContext context) {
    final question = _shown;
    return Scaffold(
      appBar: AppBar(title: const Text('Who won the trick')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: question == null
              ? DrillResult(
                  stars: _stars ?? 0,
                  mistakes: _drill.mistakes,
                  elapsed: _clock.elapsed,
                  limit: widget.limit,
                  onAgain: _restart,
                  perfect: 'Perfect! You can read a trick.',
                )
              : _question(context, question),
        ),
      ),
    );
  }

  Widget _question(BuildContext context, TrickQuestion q) {
    final theme = Theme.of(context);
    final missed = _missed;
    final isAnswered = missed != null || _wasRight;
    return Column(
      children: [
        Text(
          'The highest trump wins.\n'
          'No trump? The highest card of the suit led wins.',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          '${_drill.remaining + (isAnswered ? 1 : 0)} left · '
          '3 stars: no mistakes in ${widget.limit.inSeconds} s',
          style: theme.textTheme.bodySmall,
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = ((constraints.maxWidth - 4 * 12) / 4).clamp(
                40.0,
                90.0,
              );
              // Scales down to fit a short screen; never scrolls.
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    Text(
                      'Tap the card that won',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < q.cards.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CardWidget(
                                  q.cards[i],
                                  width: width,
                                  isHintShown: false,
                                  // After a miss, the lifted card won.
                                  selected: missed != null && i == q.winner,
                                  onTap: isAnswered ? null : () => _answer(i),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  i == 0 ? 'Led' : _ordinal(i),
                                  style: i == 0
                                      ? theme.textTheme.labelLarge?.copyWith(
                                          fontWeight: FontWeight.w900,
                                          color: theme.colorScheme.primary,
                                        )
                                      : theme.textTheme.labelMedium,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Text(
            missed != null
                ? 'Not quite. ${trickReasonText(missed)}'
                : _wasRight
                ? 'Right'
                : '',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: missed != null
                  ? Colors.red.shade700
                  : Colors.green.shade700,
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: missed != null
              ? FilledButton.tonal(onPressed: _next, child: const Text('Next'))
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  static String _ordinal(int i) => switch (i) {
    1 => '2nd',
    2 => '3rd',
    _ => '4th',
  };
}
