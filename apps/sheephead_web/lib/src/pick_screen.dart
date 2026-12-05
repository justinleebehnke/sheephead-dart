import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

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

String _signed(int n) => n < 0 ? '−${-n}' : '+$n';

/// The AI's count for one hand, card by card, against its seat's need.
String pickCountText(PickHand h) {
  final parts = [
    for (var i = 0; i < h.hand.length; i++)
      '${_label(h.hand[i])} ${h.values[i] < 0 ? '−${-h.values[i]}' : h.values[i]}',
  ];
  return '${parts.join(' · ')} = ${h.count}';
}

/// How far a hand is past (or short of) the line, in words.
String pickMarginText(PickHand h) {
  final margin = h.count - h.need;
  return 'Count ${h.count}, needs ${h.need}: ${_signed(margin)}';
}

/// C.6: which of two hands is the safer pick, compared with our AI's
/// count. There is rarely a sure pick or pass, so nothing here is
/// called right or wrong: the player sees how our AI orders the risk.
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

  /// The player's order, safer first, once a hand is tapped.
  List<int> _ranking = [];

  /// Pairs out of order in the answer just given; null while answering.
  int? _outOfOrder;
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

  void _tap(int hand) {
    final question = _shown;
    if (question == null || _outOfOrder != null) return;
    _clock.start();
    setState(() {
      _ranking = [..._ranking, hand];
      // The hand left over can only be the riskier one.
      if (_ranking.length == question.hands.length - 1) {
        _ranking = [
          ..._ranking,
          for (var i = 0; i < question.hands.length; i++)
            if (!_ranking.contains(i)) i,
        ];
      }
      if (_ranking.length == question.hands.length) {
        _outOfOrder = _drill.answer(_ranking);
      }
    });
    // The same order as the AI moves on by itself, except on close calls,
    // where the counts are the lesson.
    if (_outOfOrder == 0 && !_isAdvanced) {
      _advance = Timer(const Duration(milliseconds: 900), _next);
    }
  }

  void _next() {
    if (!mounted) return;
    setState(() {
      _ranking = [];
      _outOfOrder = null;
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
    _ranking = [];
    _outOfOrder = null;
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
          padding: const EdgeInsets.all(12),
          child: question == null
              ? DrillResult(
                  stars: _stars ?? 0,
                  mistakes: _drill.mistakes,
                  elapsed: _clock.elapsed,
                  limit: widget.limit,
                  onAgain: _restart,
                  perfect: 'You weigh the risk just like our AI!',
                )
              : _question(context, question),
        ),
      ),
    );
  }

  String get _intro => switch (widget.level) {
    PickLevel.basic =>
      'Which hand is the safer pick? Tap it.\n'
          'Count your trump, and the high ones most of all.',
    PickLevel.intermediate =>
      'Which is the safer pick? Each hand is in a different seat: '
          'the later you choose, the less you need.',
    PickLevel.advanced =>
      'Close calls: which is the safer pick? Our AI\'s judgement, from our '
          'research (it may change as the AI improves).',
  };

  Widget _question(BuildContext context, PickQuestion q) {
    final theme = Theme.of(context);
    final limit = widget.limit;
    final isAnswered = _outOfOrder != null;
    final seats = {for (final h in q.hands) h.seat};
    return Column(
      children: [
        Text(
          _intro,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          '${_drill.remaining + (isAnswered ? 1 : 0)} left'
          '${limit == null ? '' : ' · 3 stars: our AI\'s order every time, in ${limit.inSeconds} s'}',
          style: theme.textTheme.bodySmall,
        ),
        if (q.isSeatShown && seats.length == 1) ...[
          const SizedBox(height: 4),
          Text(
            'You are ${seatText(seats.single)}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: theme.colorScheme.primary,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = ((constraints.maxWidth - 56 - 6 * 4) / 6).clamp(
                30.0,
                70.0,
              );
              // Scales down to fit a short screen; never scrolls.
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    for (var i = 0; i < q.hands.length; i++)
                      _handRow(
                        theme,
                        q,
                        i,
                        width,
                        showsSeat: q.isSeatShown && seats.length > 1,
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        if (isAnswered) _feedback(),
        const SizedBox(height: 8),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: isAnswered && (_outOfOrder! > 0 || _isAdvanced)
              ? FilledButton(onPressed: _next, child: const Text('Next'))
              : Center(
                  child: Text(
                    isAnswered ? '' : 'Tap the safer pick',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
        ),
      ],
    );
  }

  /// One hand, its place in the player's ranking and, once answered, in
  /// our AI's, with the AI's count.
  Widget _handRow(
    ThemeData theme,
    PickQuestion q,
    int index,
    double width, {
    required bool showsSeat,
  }) {
    final h = q.hands[index];
    final mine = _ranking.indexOf(index);
    final isAnswered = _outOfOrder != null;
    final ai = q.safestFirst.indexOf(index);
    final agrees = mine == ai;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: mine == 0
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: Key('pick-hand-$index'),
          borderRadius: BorderRadius.circular(10),
          onTap: () => _tap(index),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showsSeat || isAnswered)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 4),
                    child: Text(
                      [
                        if (showsSeat) 'You are ${seatText(h.seat)}',
                        if (isAnswered) pickMarginText(h),
                      ].join(' · '),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 52,
                      child: Column(
                        children: [
                          _rankBadge(theme, mine),
                          if (isAnswered && !agrees) ...[
                            const SizedBox(height: 4),
                            Text(
                              ai == 0 ? 'Our AI' : '',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    for (final card in h.hand)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: CardWidget(
                          card,
                          width: width,
                          isHintShown: false,
                        ),
                      ),
                  ],
                ),
                if (isAnswered && _isAdvanced)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, top: 4),
                    child: Text(
                      pickCountText(h),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _rankBadge(ThemeData theme, int place) => CircleAvatar(
    radius: 18,
    backgroundColor: place == 0
        ? theme.colorScheme.primary
        : theme.colorScheme.outlineVariant,
    child: Text(
      place == 0 ? '✓' : '',
      style: TextStyle(
        fontWeight: FontWeight.bold,
        color: place == 0
            ? theme.colorScheme.onPrimary
            : theme.colorScheme.onSurface,
      ),
    ),
  );

  Widget _feedback() {
    final same = _outOfOrder == 0;
    return Text(
      same
          ? 'Same order as our AI.'
          : 'Our AI finds the other hand safer: see the counts.',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.bold,
        color: same ? Colors.green.shade700 : Colors.orange.shade900,
      ),
    );
  }
}
