import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_guide.dart';
import 'card_widget.dart';
import 'drill_result.dart';

String _label(Card card) => '${rankText(card.rank)}${suitText(card.suit)}';

/// Where the player sits in the pick order, as a phrase.
String seatText(int seat) => switch (seat) {
  0 => 'first to choose',
  1 => 'second to choose',
  2 => 'third to choose',
  _ => 'the dealer, last to choose',
};

/// What the AI would do with the hand, in plain words (no count needed).
String pickReasonText(PickQuestion q, PickLevel level) {
  final trump = q.hand.where(isTrumpCard).length;
  final trumpText = trump == 1 ? '1 trump' : '$trump trump';
  final best = q.hand.contains(const Card(Suit.clubs, Rank.queen))
      ? ', with the Q♣'
      : '';
  final where = 'when you are ${seatText(q.seat)}';
  return switch ((level, q.isPick)) {
    (PickLevel.basic, true) => '$trumpText$best: strong from any seat. Pick.',
    (PickLevel.basic, false) =>
      'Only $trumpText: too weak from any seat. Pass.',
    (_, true) => '$trumpText$best is enough $where. Pick.',
    (_, false) => '$trumpText$best is not enough $where. Pass.',
  };
}

/// The AI's count for the hand, card by card.
String pickCountText(PickQuestion q) {
  final parts = [
    for (var i = 0; i < q.hand.length; i++)
      '${_label(q.hand[i])} ${q.values[i] < 0 ? '−${-q.values[i]}' : q.values[i]}',
  ];
  return '${parts.join(' · ')}\n'
      '= ${q.count}; ${seatText(q.seat)} picks at ${q.need}.';
}

/// C.6: pick or pass, judged against the AI's count. Basic hides the seat;
/// intermediate and advanced show it. Advanced has no clock and speaks of
/// the AI's call, not a sure answer.
class PickScreen extends StatefulWidget {
  const PickScreen({
    super.key,
    required this.title,
    required this.level,
    required this.drill,
    required this.again,
    required this.rater,
    required this.limit,
    required this.onFinished,
  });

  final String title;
  final PickLevel level;
  final IPickDrill drill;

  /// A fresh drill, for "Try again".
  final IPickDrill Function() again;
  final IStarRater rater;

  /// The time for 3 stars; null for no clock.
  final Duration? limit;
  final void Function(int stars) onFinished;

  @override
  State<PickScreen> createState() => _PickScreenState();
}

class _PickScreenState extends State<PickScreen> {
  late IPickDrill _drill = widget.drill;
  final _clock = Stopwatch();
  PickQuestion? _shown;

  /// The hand just answered, kept on screen with the AI's reasons.
  PickQuestion? _answered;
  bool _wasRight = false;
  bool _isCountShown = false;
  Timer? _advance;
  int? _stars;

  bool get _isAdvanced => widget.level == PickLevel.advanced;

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

  void _answer({required bool isPick}) {
    final question = _shown;
    if (question == null || _answered != null) return;
    _clock.start();
    final isRight = _drill.answer(isPick: isPick);
    setState(() {
      _wasRight = isRight;
      _answered = question;
      _isCountShown = _isAdvanced;
    });
    // A right answer moves on by itself, except on close calls, where the
    // count is the lesson.
    if (isRight && !_isAdvanced) {
      _advance = Timer(const Duration(milliseconds: 600), _next);
    }
  }

  void _next() {
    if (!mounted) return;
    setState(() {
      _answered = null;
      _isCountShown = false;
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
    _answered = null;
    _isCountShown = false;
    _stars = null;
    _shown = _drill.current;
  });

  @override
  Widget build(BuildContext context) {
    final question = _shown;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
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
                  perfect: _isAdvanced
                      ? 'You pick just like our AI!'
                      : 'Perfect! You know a good hand.',
                )
              : _question(context, question),
        ),
      ),
    );
  }

  String get _intro => switch (widget.level) {
    PickLevel.basic =>
      'Would you pick this hand, from any seat?\n'
          'Count your trump, and the high ones most of all.',
    PickLevel.intermediate =>
      'Your seat matters: the later you choose, the less you need.',
    PickLevel.advanced =>
      'Close calls: no sure answer. Our AI\'s choice, from our research '
          '(it may change as the AI improves).',
  };

  Widget _question(BuildContext context, PickQuestion q) {
    final theme = Theme.of(context);
    final answered = _answered;
    final limit = widget.limit;
    return Column(
      children: [
        Text(
          _intro,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          '${_drill.remaining + (answered != null ? 1 : 0)} left'
          '${limit == null ? '' : ' · 3 stars: no mistakes in ${limit.inSeconds} s'}',
          style: theme.textTheme.bodySmall,
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = ((constraints.maxWidth - 6 * 8) / 6).clamp(
                40.0,
                80.0,
              );
              // Scales down to fit a short screen; never scrolls.
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    if (q.isSeatShown) ...[
                      Text(
                        'You are ${seatText(q.seat)}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final card in q.hand)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: CardWidget(
                              card,
                              width: width,
                              isHintShown: false,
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
        if (answered != null) _feedback(theme, answered),
        const SizedBox(height: 8),
        SizedBox(
          height: 56,
          child: answered != null && (!_wasRight || _isAdvanced)
              ? SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    onPressed: _next,
                    child: const Text('Next'),
                  ),
                )
              : Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: FilledButton(
                          onPressed: answered == null
                              ? () => _answer(isPick: true)
                              : null,
                          child: const Text(
                            'Pick',
                            style: TextStyle(fontSize: 20),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: FilledButton.tonal(
                          onPressed: answered == null
                              ? () => _answer(isPick: false)
                              : null,
                          child: const Text(
                            'Pass',
                            style: TextStyle(fontSize: 20),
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

  Widget _feedback(ThemeData theme, PickQuestion q) {
    final color = _wasRight ? Colors.green.shade700 : Colors.red.shade700;
    final verdict = _isAdvanced
        ? '${_wasRight ? 'Same as' : 'Different from'} our AI: '
              '${q.isPick ? 'it picks' : 'it passes'}.'
        : _wasRight
        ? 'Right'
        : 'Not quite. ${pickReasonText(q, widget.level)}';
    return Column(
      children: [
        Text(
          verdict,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        if (_isCountShown) ...[
          const SizedBox(height: 4),
          Text(
            pickCountText(q),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          Text(
            q.scale,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall,
          ),
        ] else if (!_wasRight)
          TextButton(
            onPressed: () => setState(() => _isCountShown = true),
            child: const Text('How our AI counts it'),
          ),
      ],
    );
  }
}
