import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_widget.dart';
import 'drill_result.dart';

/// A multiple-choice lesson: rows of cards, a prompt and the options. When
/// every option names a card of the last row (what to lead, what to
/// play), the cards themselves are tapped. A [isJudgement] lesson is the
/// AI's call on the margin: no clock, the reasons always shown, and the
/// verdict is "same as / different from our AI".
class ChoiceScreen extends StatefulWidget {
  const ChoiceScreen({
    super.key,
    required this.title,
    required this.tip,
    required this.drill,
    required this.again,
    required this.rater,
    required this.limit,
    required this.onFinished,
    this.isJudgement = false,
  });

  final String title;
  final String tip;
  final IChoiceDrill drill;

  /// A fresh drill, for "Try again".
  final IChoiceDrill Function() again;
  final IStarRater rater;

  /// The time for 3 stars; null for no clock.
  final Duration? limit;
  final void Function(int stars) onFinished;
  final bool isJudgement;

  @override
  State<ChoiceScreen> createState() => _ChoiceScreenState();
}

class _ChoiceScreenState extends State<ChoiceScreen> {
  late IChoiceDrill _drill = widget.drill;
  final _clock = Stopwatch();
  ChoiceQuestion? _shown;
  ChoiceQuestion? _answered;
  int? _chosen;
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
    if (question == null || _answered != null) return;
    _clock.start();
    final isRight = _drill.answer(index);
    setState(() {
      _wasRight = isRight;
      _answered = question;
      _chosen = index;
    });
    if (isRight && !widget.isJudgement) {
      _advance = Timer(const Duration(milliseconds: 600), _next);
    }
  }

  void _next() {
    if (!mounted) return;
    setState(() {
      _answered = null;
      _chosen = null;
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
    _chosen = null;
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
                  perfect: widget.isJudgement
                      ? 'You think just like our AI!'
                      : 'Perfect!',
                )
              : _question(context, question),
        ),
      ),
    );
  }

  /// The cards of the last row that the options name, in option order, or
  /// null when the options are not cards.
  List<Card>? _cardOptions(ChoiceQuestion q) {
    if (q.rows.isEmpty) return null;
    final cards = q.rows.last.cards;
    final named = [
      for (final o in q.options)
        for (final c in cards)
          if (c.label == o) c,
    ];
    return named.length == q.options.length ? named : null;
  }

  Widget _question(BuildContext context, ChoiceQuestion q) {
    final theme = Theme.of(context);
    final answered = _answered;
    final cardOptions = _cardOptions(q);
    final limit = widget.limit;
    return Column(
      children: [
        Text(
          widget.tip,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          '${_drill.remaining + (answered != null ? 1 : 0)} left'
          '${limit == null ? '' : ' · 3 stars: no mistakes in ${limit.inSeconds} s'}',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Scales down to fit a short screen; never scrolls.
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    for (var r = 0; r < q.rows.length; r++)
                      _row(
                        theme,
                        q.rows[r],
                        constraints.maxWidth,
                        isTappable:
                            cardOptions != null && r == q.rows.length - 1,
                        q: q,
                      ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth,
                      ),
                      child: Text(
                        q.prompt,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (answered != null) _feedback(answered),
        const SizedBox(height: 8),
        if (answered != null && (!_wasRight || widget.isJudgement))
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.tonal(
              onPressed: _next,
              child: const Text('Next'),
            ),
          )
        else if (cardOptions == null)
          _options(q),
      ],
    );
  }

  Widget _row(
    ThemeData theme,
    CardRow row,
    double maxWidth, {
    required bool isTappable,
    required ChoiceQuestion q,
  }) {
    final width = ((maxWidth - row.cards.length * 8) / row.cards.length).clamp(
      36.0,
      72.0,
    );
    final answered = _answered;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          Text(row.label, style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final card in row.cards)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: CardWidget(
                    card,
                    width: width,
                    isHintShown: false,
                    // After an answer, the lifted cards are the right ones.
                    selected:
                        isTappable &&
                        answered != null &&
                        answered.answers.any(
                          (a) => answered.options[a] == card.label,
                        ),
                    onTap: isTappable && answered == null
                        ? () => _answer(q.options.indexOf(card.label))
                        : null,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _options(ChoiceQuestion q) {
    final answered = _answered;
    final isShort = q.options.every((o) => o.length <= 16);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = isShort && q.options.length > 2
            ? (constraints.maxWidth - 8) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < q.options.length; i++)
              SizedBox(
                width: width,
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    backgroundColor: answered == null
                        ? null
                        : answered.answers.contains(i)
                        ? Colors.green.shade100
                        : i == _chosen
                        ? Colors.red.shade100
                        : null,
                  ),
                  onPressed: answered == null ? () => _answer(i) : null,
                  child: Text(q.options[i], textAlign: TextAlign.center),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _feedback(ChoiceQuestion q) {
    final color = _wasRight ? Colors.green.shade700 : Colors.red.shade700;
    final right = q.options[q.answers.first];
    final verdict = widget.isJudgement
        ? '${_wasRight ? 'Same as' : 'Different from'} our AI: $right.'
        : _wasRight
        ? 'Right'
        : 'Not quite: $right.';
    final isWhyShown = !_wasRight || widget.isJudgement;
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
        if (isWhyShown)
          Text(
            q.why,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13),
          ),
      ],
    );
  }
}
