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

/// Why the legal cards are legal, in a sentence.
String followReasonText(FollowQuestion q) {
  final suit = _suitName(q.lead.suit);
  return switch (q.reason) {
    FollowReason.followTrump =>
      '${_label(q.lead)} is trump, so you must play trump.',
    FollowReason.noTrump => 'Trump was led and you have none: play anything.',
    FollowReason.followSuit => 'You have $suit, so you must play $suit.',
    FollowReason.queenJackIsTrump =>
      'Queens and jacks are trump, not $suit. Play your plain $suit.',
    FollowReason.onlyQueenJackOfSuit =>
      'Your queen or jack is trump, not $suit. '
          'With no $suit, play anything.',
    FollowReason.noSuit => 'You have no $suit: play anything.',
  };
}

/// C.3: a card is led; tap the cards in the hand you may play, then Check.
/// With none tapped the button says any card is fine, which answers with
/// the whole hand, so "no limit" never means tapping every card. The clock starts on the first check.
class FollowScreen extends StatefulWidget {
  const FollowScreen({
    super.key,
    required this.drill,
    required this.again,
    required this.rater,
    required this.limit,
    required this.onFinished,
  });

  final IFollowDrill drill;

  /// A fresh drill, for "Try again".
  final IFollowDrill Function() again;
  final IStarRater rater;
  final Duration limit;
  final void Function(int stars) onFinished;

  @override
  State<FollowScreen> createState() => _FollowScreenState();
}

class _FollowScreenState extends State<FollowScreen> {
  late IFollowDrill _drill = widget.drill;
  final _clock = Stopwatch();
  FollowQuestion? _shown;
  final _chosen = <Card>{};

  /// After a wrong check: the question, kept on screen with its answer.
  FollowQuestion? _missed;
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

  void _check() {
    final question = _shown;
    if (question == null) return;
    _clock.start();
    final isRight = _drill.answer(
      _chosen.isEmpty ? question.hand.toSet() : {..._chosen},
    );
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
      _chosen.clear();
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
    _chosen.clear();
    _missed = null;
    _wasRight = false;
    _stars = null;
    _shown = _drill.current;
  });

  @override
  Widget build(BuildContext context) {
    final question = _shown;
    return Scaffold(
      appBar: AppBar(title: const Text('Following suit')),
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
                  perfect: 'Perfect! You know what you may play.',
                )
              : _question(context, question),
        ),
      ),
    );
  }

  Widget _question(BuildContext context, FollowQuestion q) {
    final theme = Theme.of(context);
    final missed = _missed;
    final isAnswered = missed != null || _wasRight;
    return Column(
      children: [
        Text(
          'Follow what was led if you can.\n'
          'Trump led: play trump. Fail led: play that suit.',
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
              final width = ((constraints.maxWidth - 6 * 8) / q.hand.length)
                  .clamp(40.0, 80.0);
              // Scales down to fit a short screen; never scrolls.
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    Text('Led', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 8),
                    CardWidget(q.lead, width: 72, isHintShown: false),
                    const SizedBox(height: 24),
                    Text(
                      'Only some cards allowed? Tap them',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final card in q.hand)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: CardWidget(
                              card,
                              width: width,
                              isHintShown: false,
                              // After a miss, the lifted cards are the answer.
                              selected: missed != null
                                  ? q.legal.contains(card)
                                  : _chosen.contains(card),
                              onTap: isAnswered
                                  ? null
                                  : () => setState(
                                      () => _chosen.contains(card)
                                          ? _chosen.remove(card)
                                          : _chosen.add(card),
                                    ),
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
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Text(
            missed != null
                ? 'Not quite. ${followReasonText(missed)}'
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
              : FilledButton(
                  onPressed: isAnswered ? null : _check,
                  child: Text(
                    _chosen.isEmpty ? 'Any card is fine' : 'Check',
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
        ),
      ],
    );
  }
}
