import 'dart:math';

import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_widget.dart';
import 'hand_step_text.dart';
import 'score_text.dart';

/// A finished hand, every card face up, gone through one step at a time
/// from the deal, with what the AI would have done at every decision.
class HandReviewScreen extends StatefulWidget {
  const HandReviewScreen({
    super.key,
    required this.review,
    required this.me,
    required this.nameOf,
    this.onComment,
  });

  final HandReviewDto review;

  /// Whose chair the table is seen from.
  final PlayerId me;
  final String Function(PlayerId) nameOf;

  /// Asked to comment on a step, by its place in the review; null where a
  /// comment would go nowhere.
  final void Function(int step)? onComment;

  @override
  State<HandReviewScreen> createState() => _HandReviewScreenState();
}

class _HandReviewScreenState extends State<HandReviewScreen> {
  int _at = 0;

  @override
  Widget build(BuildContext context) {
    final steps = widget.review.steps;
    final step = steps[_at];
    final text = HandStepText(widget.me, widget.nameOf);
    final isLast = _at == steps.length - 1;
    final onComment = widget.onComment;
    return Scaffold(
      backgroundColor: const Color(0xFF1B5E20),
      appBar: AppBar(
        toolbarHeight: 48,
        title: const Text('Hand review'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: Text('${_at + 1} of ${steps.length}')),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _Table(step: step, me: widget.me, text: text),
            ),
            SizedBox(
              height: MediaQuery.sizeOf(context).height < 560 ? 124 : 164,
              width: double.infinity,
              // A new step is read from its top.
              child: SingleChildScrollView(
                key: ValueKey(_at),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _Said(step: step, me: widget.me, text: text),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        disabledForegroundColor: Colors.white54,
                        disabledBackgroundColor: Colors.white12,
                      ),
                      onPressed: _at == 0 ? null : () => setState(() => _at--),
                      child: const Text('Back'),
                    ),
                  ),
                  if (onComment != null)
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => onComment(_at),
                      child: const Text('Comment'),
                    )
                  else
                    const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: isLast
                          ? () => Navigator.of(context).maybePop()
                          : () => setState(() => _at++),
                      child: Text(isLast ? 'Done' : 'Next'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What happened, and the AI's opinion of it.
class _Said extends StatelessWidget {
  const _Said({required this.step, required this.me, required this.text});
  final HandReviewStepDto step;
  final PlayerId me;
  final HandStepText text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        text.describe(step),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
      if (step.aiChoice != null) ...[
        const SizedBox(height: 4),
        Text(
          step.isAsAi ? 'Our AI agrees.' : 'Our AI would: ${step.summary}',
          style: TextStyle(
            color: step.isAsAi ? Colors.white : Colors.amberAccent,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          '${text.adviceTo(step)}${step.reasons.join(' ')}',
          style: const TextStyle(color: Colors.white),
        ),
      ],
    ],
  );
}

/// The four hands around the trick, sized from the space there is.
class _Table extends StatelessWidget {
  const _Table({required this.step, required this.me, required this.text});
  final HandReviewStepDto step;
  final PlayerId me;
  final HandStepText text;

  static const _gap = 2.0;
  static const _line = 18.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = min(box.maxWidth, 560.0);
      final card = max(12.0, min(w / 12, (box.maxHeight - 80) / 7));
      final side = card * 3 + _gap * 2;
      final row = _line + card * 1.4;
      final middle = Size(w - 2 * side - 24, box.maxHeight - 2 * row - 16);
      // From the reviewer's chair; from the first seat if they sat out.
      final mine = max(0, step.hands.indexWhere((h) => h.playerId == me));
      RevealedHandDto at(int turn) =>
          step.hands[(mine + turn) % step.hands.length];
      return Center(
        child: SizedBox(
          width: w,
          child: Stack(
            children: [
              Align(
                alignment: Alignment.topCenter,
                child: _hand(at(2), card, w),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: _hand(at(1), card, side, isSide: true),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: _hand(at(3), card, side, isSide: true),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: _hand(at(0), card, w / 2 + card),
              ),
              if (step.buried.isNotEmpty)
                Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: _labelled('Buried', step.buried, card),
                  ),
                ),
              Center(
                child: SizedBox.fromSize(
                  size: middle,
                  child: _middle(at, middle, card),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _middle(RevealedHandDto Function(int) at, Size space, double card) {
    if (step.results.isNotEmpty) return _results();
    if (step.blind.isNotEmpty) {
      return Center(child: _labelled('Blind', step.blind, card));
    }
    final size = min((space.width - 8) / 3, (space.height - 4) / 2.8);
    return Stack(
      children: [
        for (final (turn, place) in const [
          Alignment.bottomCenter,
          Alignment.centerLeft,
          Alignment.topCenter,
          Alignment.centerRight,
        ].indexed)
          for (final played in step.trick)
            if (played.playerId == at(turn).playerId)
              Align(
                alignment: place,
                child: _outlined(
                  played.card,
                  size,
                  isOutlined: played.playerId == step.trickWinnerId,
                ),
              ),
      ],
    );
  }

  /// The card that took the trick stands out.
  Widget _outlined(Card card, double size, {required bool isOutlined}) =>
      DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.12),
          border: isOutlined ? Border.all(color: Colors.amber, width: 3) : null,
        ),
        child: CardWidget(card, width: size),
      );

  Widget _results() => Center(
    child: FittedBox(
      child: Column(
        children: [
          for (final s in step.results)
            Text(
              '${text.name(s.id)}  ${signedScore(s.handPoints)}',
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
        ],
      ),
    ),
  );

  Widget _labelled(String label, List<Card> cards, double card) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [_name(label, Colors.white70), _cards(cards, card)],
  );

  Widget _hand(
    RevealedHandDto hand,
    double card,
    double width, {
    bool isSide = false,
  }) {
    final role = _role(hand.playerId);
    final name = text.name(hand.playerId);
    final color = hand.playerId == text.mover(step)
        ? Colors.amberAccent
        : Colors.white;
    return SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isSide) ...[
            _name(name, color),
            if (role != null) _name(role, color),
          ] else
            _name([name, ?role].join(' · '), color),
          _cards(hand.cards, card),
        ],
      ),
    );
  }

  Widget _name(String words, Color color) => SizedBox(
    height: _line,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(words, style: TextStyle(color: color, fontSize: 13)),
    ),
  );

  Widget _cards(List<Card> cards, double card) => Wrap(
    alignment: WrapAlignment.center,
    spacing: _gap,
    runSpacing: _gap,
    children: [for (final c in cards) CardWidget(c, width: card)],
  );

  String? _role(PlayerId id) {
    final roles = [
      if (id == step.pickerId) step.isGoingAlone ? 'picker, alone' : 'picker',
      if (id == step.partnerId) 'partner',
      if (id == step.stealerId) 'stole',
      if (id == step.dealerId) 'dealer',
    ];
    return roles.isEmpty ? null : roles.join(', ');
  }
}
