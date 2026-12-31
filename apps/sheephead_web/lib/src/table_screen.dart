import 'package:flutter/material.dart' hide Card;
import 'package:flutter/services.dart';
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_guide.dart';
import 'badge_strip.dart';
import 'card_widget.dart';
import 'event_overlay.dart';
import 'counting.dart';

import 'shake.dart';
import 'table_controller.dart';
import 'partner_gauge.dart';
import 'seat_tokens.dart';
import 'trick_center.dart';

class TableScreen extends StatelessWidget {
  const TableScreen({super.key, required this.controller});

  final TableController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final view = controller.view;
        return CardGuideScope(
          isOn: controller.showsCardGuide,
          child: Scaffold(
            backgroundColor: const Color(0xFF1B5E20),
            appBar: AppBar(
              title: Text(
                controller.tableCode == null
                    ? 'Sheephead — vs computer'
                    : controller.isObserving
                    ? 'Watching table ${controller.tableCode}'
                    : 'Table ${controller.tableCode}',
              ),
              actions: [
                if (controller.tableCode != null)
                  IconButton(
                    tooltip: 'Copy invite link',
                    icon: const Icon(Icons.link),
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(
                          text: Uri.base
                              .removeFragment()
                              .replace(
                                queryParameters: {
                                  controller.inviteParameter:
                                      controller.tableCode,
                                },
                              )
                              .toString(),
                        ),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Invite link copied: send it to a friend',
                          ),
                        ),
                      );
                    },
                  ),
                // Every card played so far: a counting aid, so not where
                // players must remember the cards themselves.
                if ((controller.areHelpsAllowed || controller.isReview) &&
                    view.isCountingAidAllowed)
                  IconButton(
                    tooltip: 'Tricks taken this hand',
                    icon: const Icon(Icons.history),
                    onPressed: view.phase is TrickPlayPhaseViewDto
                        ? () => _showHistory(
                            context,
                            controller.isWatching ? null : view.id,
                            controller.nameOf,
                            (view.phase as TrickPlayPhaseViewDto).history,
                            bury: view.myBury,
                            isGuided: controller.showsCardGuide,
                          )
                        : null,
                  ),
                if (!controller.isWatching &&
                    !controller.isAutopilot &&
                    controller.areHelpsAllowed)
                  IconButton(
                    tooltip: 'Play for me',
                    icon: const Icon(Icons.directions_walk),
                    onPressed: () => controller.setAutopilot(on: true),
                  ),
                if (!controller.isWatching && controller.areHelpsAllowed)
                  TextButton.icon(
                    onPressed: controller.hint,
                    icon: const Icon(Icons.lightbulb_outline),
                    label: const Text('Hint'),
                  ),
                IconButton(
                  key: const Key('speed'),
                  tooltip: 'Pace',
                  icon: const Icon(Icons.speed),
                  onPressed: () => _showPace(context, controller),
                ),
                PopupMenuButton<VoidCallback>(
                  tooltip: 'Help settings',
                  onSelected: (toggle) => toggle(),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: () => _showFeedback(context, controller),
                      child: const Text('Report a problem or idea'),
                    ),
                    PopupMenuItem(
                      key: const Key('table-key'),
                      value: () => showTokenKey(context),
                      child: const Text('Key to the table'),
                    ),
                    if (controller.areHelpsAllowed)
                      CheckedPopupMenuItem(
                        value: controller.toggleAutoHint,
                        checked: controller.isAutoHint,
                        child: const Text('Hint automatically'),
                      ),
                    if (controller.areHelpsAllowed)
                      CheckedPopupMenuItem(
                        value: controller.toggleSecondLook,
                        checked: controller.isSecondLook,
                        child: const Text('Ask if I stray from the hint'),
                      ),
                    CheckedPopupMenuItem(
                      value: controller.toggleStealOffers,
                      checked: controller.isStealOffered,
                      child: const Text('Offer me the blind steal'),
                    ),
                    if (controller.areHelpsAllowed)
                      CheckedPopupMenuItem(
                        value: controller.toggleCardGuide,
                        checked: controller.isCardGuide,
                        child: const Text('Card guide'),
                      ),
                    CheckedPopupMenuItem(
                      value: controller.toggleIllegalDimmed,
                      checked: controller.isIllegalDimmed,
                      child: const Text('Dim cards I can\'t play'),
                    ),
                    if (controller.isCountingAidAllowed) ...[
                      CheckedPopupMenuItem(
                        value: controller.toggleCardTracker,
                        checked: controller.showsCardTracker,
                        child: const Text('Card tracker'),
                      ),
                      CheckedPopupMenuItem(
                        value: controller.toggleTrumpCount,
                        checked: controller.showsTrumpCount,
                        child: const Text('Trump count'),
                      ),
                      CheckedPopupMenuItem(
                        value: controller.toggleHandPoints,
                        checked: controller.showsHandPoints,
                        child: const Text('Points this hand'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final table = Stack(
                        children: [
                          Positioned.fill(
                            child: _TableArea(
                              view: view,
                              piles: controller.pilePoints,
                              showsPilePoints: controller.showsHandPoints,
                              showsPartner: controller.areHelpsAllowed,
                              sweepAfter: switch (controller.trickSeconds) {
                                null => null,
                                final s => Duration(
                                  milliseconds: (s * 1000).round(),
                                ),
                              },
                              nameOf: controller.nameOf,
                              isObserving: controller.isWatching,
                            ),
                          ),
                          Positioned.fill(
                            child: _DealOverlay(controller: controller),
                          ),
                          Positioned.fill(
                            child: EventOverlay(controller: controller),
                          ),
                        ],
                      );
                      final column = Column(
                        children: [
                          if (controller.connection != null)
                            _Banner(controller.connection!, Colors.orange),
                          if (controller.isAutopilot)
                            _AwayBanner(
                              onBack: () => controller.setAutopilot(on: false),
                            ),
                          if (view.isISittingOut)
                            const _Banner(
                              'You deal this hand and sit out: watching it '
                              'face up.',
                              Colors.lightBlueAccent,
                            )
                          else if (view.sittingOutId case final sitter?)
                            _Banner(
                              '${controller.nameOf(sitter)} deals and sits '
                              'out this hand.',
                              Colors.white70,
                            ),
                          if (controller.observers.isNotEmpty)
                            _Banner(
                              observingText(controller.observers),
                              Colors.purpleAccent.shade100,
                            ),
                          // Away, the computer plays: nothing to wait on.
                          if (controller.waiting case final waiting?
                              when !controller.isAutopilot)
                            _WaitingBanner(
                              text: waiting.text,
                              onSeatComputer: switch (waiting.openSeat) {
                                final int seat => () => controller.seatComputer(
                                  seat,
                                ),
                                null => null,
                              },
                            ),
                          if (view.isLeaster)
                            const _Banner(
                              'Leaster: everyone passed. Fewest points wins.',
                              Colors.lightBlueAccent,
                            ),
                          _InfoLine(
                            view: view,
                            showHighestOut: controller.showsCardGuide,
                          ),
                          // Points this hand show on each player's pile.
                          if (controller.showsCardTracker ||
                              controller.showsTrumpCount)
                            _CountingAids(controller: controller),
                          if (controller.turnClock case final clock?)
                            _TurnClockBar(
                              text:
                                  clock.seat == view.id.value &&
                                      !controller.isWatching
                                  ? 'Your turn: ${controller.secondsLeft}s left'
                                  : '${controller.nameOf(PlayerId(clock.seat))}: '
                                        '${controller.secondsLeft}s left',
                              onMoreTime:
                                  clock.seat == view.id.value &&
                                      clock.canExtend &&
                                      !controller.isWatching
                                  ? controller.askMoreTime
                                  : null,
                            ),
                          // Everything else keeps its size; the table
                          // takes what is left, and fits itself to it.
                          Expanded(child: table),
                          _MessageBar(
                            controller.message,
                            isThinking: controller.isThinking,
                            onThinkHarder: controller.canThinkHarder
                                ? controller.thinkHarder
                                : null,
                          ),
                          _ActionPanel(controller: controller),
                          if (view.revealed case final revealed?)
                            _Revealed(
                              revealed: revealed,
                              nameOf: controller.nameOf,
                              // A player's own hand is shown below as usual.
                              hidden: controller.isWatching ? null : view.id,
                            ),
                          if (!controller.isWatching)
                            _Hand(controller: controller),
                          // Clear space for the hosting badge.
                          const SizedBox(height: badgeStrip),
                        ],
                      );
                      return column;
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A suit symbol for text on the felt. Asked for as plain text, never as
/// an emoji (which ignores the colour and draws ♣ ♠ black on the green),
/// and coloured for the dark felt: white for the black suits, light red
/// for the red ones.
TextSpan feltSuit(Suit suit, TextStyle style, {bool isDim = false}) {
  final isRed = suit == Suit.hearts || suit == Suit.diamonds;
  final color = isRed ? const Color(0xFFFF8A80) : Colors.white;
  return TextSpan(
    text: '${suitText(suit)}\uFE0E',
    style: style.copyWith(color: isDim ? color.withValues(alpha: 0.38) : color),
  );
}

/// Hands left; with the card guide on, the highest card nobody has played
/// yet. Scores sit by each player's name.
class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.view, required this.showHighestOut});
  final PlayerViewDto view;
  final bool showHighestOut;

  @override
  Widget build(BuildContext context) {
    final highest = showHighestOut ? highestCardOut(view) : null;
    const style = TextStyle(color: Colors.white70, fontSize: 13);
    final parts = <InlineSpan>[
      if (view.handsRemaining > 0)
        TextSpan(
          text: view.handsRemaining == 1
              ? 'Last hand'
              : '${view.handsRemaining} hands left',
        ),
      if (highest != null)
        TextSpan(
          children: [
            TextSpan(text: 'Highest card still out: ${rankText(highest.rank)}'),
            feltSuit(highest.suit, style),
            if (view.hand.contains(highest)) const TextSpan(text: ' (yours)'),
          ],
        ),
    ];
    if (parts.isEmpty && !view.isDoublesHand) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  for (final (i, part) in parts.indexed) ...[
                    if (i > 0) const TextSpan(text: '   |   '),
                    part,
                  ],
                ],
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          // A doubles hand: a small badge, not a bar; tap it for the rest.
          if (view.isDoublesHand)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Tooltip(
                key: const Key('doubles'),
                message: _doublesText(view),
                triggerMode: TooltipTriggerMode.tap,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    view.queuedDoublesHands > 0
                        ? '×2  +${view.queuedDoublesHands}'
                        : '×2',
                    style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A hint or refusal in one line of fixed height, so the table never jumps;
/// tap it to read the whole thing.
class _MessageBar extends StatelessWidget {
  const _MessageBar(
    this.message, {
    this.isThinking = false,
    this.onThinkHarder,
  });
  final String? message;
  final bool isThinking;

  /// Set beside a hint that a second opinion can be asked on.
  final VoidCallback? onThinkHarder;

  @override
  Widget build(BuildContext context) {
    final text = message;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
      child: SizedBox(
        height: 34,
        child: text == null
            ? null
            : Material(
                color: Colors.white.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      content: Text(text),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('OK'),
                        ),
                      ],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.black87),
                          ),
                        ),
                        if (isThinking)
                          const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          const Icon(Icons.open_in_full, size: 16),
                        if (onThinkHarder != null)
                          TextButton(
                            onPressed: onThinkHarder,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.only(left: 10),
                              minimumSize: const Size(0, 34),
                            ),
                            child: const Text('Think harder'),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

String _doublesText(PlayerViewDto view) {
  final count = view.queuedDoublesHands;
  return [
    if (view.isCutCardDoubles) 'Cut: K♦ — a round of doubles begins.',
    'Doubles hand — pays ×2',
    if (count > 0) '($count more to come)',
  ].join(' ');
}

/// Who the game is waiting for, with a way to put a computer player in a
/// seat the game is stuck on.
class _WaitingBanner extends StatelessWidget {
  const _WaitingBanner({required this.text, this.onSeatComputer});
  final String text;
  final VoidCallback? onSeatComputer;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(text, style: const TextStyle(color: Colors.black87)),
        if (onSeatComputer != null)
          TextButton.icon(
            onPressed: onSeatComputer,
            icon: const Icon(Icons.smart_toy_outlined),
            label: const Text('Seat a computer player'),
          ),
      ],
    ),
  );
}

/// Shows each new deal arriving: card backs fly from the dealer to every
/// seat in turn, with a caption saying who deals and who picks first. A tap
/// skips it; with reduced motion only the caption shows.
class _DealOverlay extends StatefulWidget {
  const _DealOverlay({required this.controller});
  final TableController controller;

  @override
  State<_DealOverlay> createState() => _DealOverlayState();
}

class _DealOverlayState extends State<_DealOverlay>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 1600);
  late final AnimationController _deal =
      AnimationController(vsync: this, duration: _duration)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) setState(() {});
        });
  int _shownDeal = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(_DealOverlay old) {
    super.didUpdateWidget(old);
    _start();
  }

  void _start() {
    final deal = widget.controller.dealNumber;
    if (deal == _shownDeal || deal == 0) return;
    _shownDeal = deal;
    _deal.forward(from: 0);
  }

  @override
  void dispose() {
    _deal.dispose();
    super.dispose();
  }

  /// Where each seat sits on screen: you at the bottom, then clockwise.
  static const _spots = [
    Alignment(0, 0.95),
    Alignment(-0.95, 0),
    Alignment(0, -0.95),
    Alignment(0.95, 0),
  ];

  String _caption(PlayerViewDto view) {
    final nameOf = widget.controller.nameOf;
    final dealer = view.isIDealer
        ? 'You deal.'
        : switch (view.opponents.where((o) => o.isDealer).firstOrNull) {
            final SeatedPlayer o => '${nameOf(o.id)} deals.',
            null => switch (view.sittingOutId) {
              final PlayerId id => '${nameOf(id)} deals and sits out.',
              null => 'A new hand is dealt.',
            },
          };
    final first = view.isMyTurnToAct
        ? 'You pick first.'
        : switch (view.opponents.where((o) => o.isToAct).firstOrNull) {
            final SeatedPlayer o => '${nameOf(o.id)} picks first.',
            null => '',
          };
    final doubles = view.isCutCardDoubles
        ? ' The K♦ was cut: a round of doubles starts.'
        : '';
    return '$dealer $first$doubles'.trim();
  }

  @override
  Widget build(BuildContext context) {
    if (!_deal.isAnimating) return const SizedBox.shrink();
    final view = widget.controller.view;
    final isReduced = MediaQuery.of(context).disableAnimations;
    final dealerSpot = view.isIDealer
        ? 0
        : switch (view.opponents.where((o) => o.isDealer).firstOrNull) {
            final SeatedPlayer o => switch (o.seat) {
              RelativeSeat.left => 1,
              RelativeSeat.across => 2,
              RelativeSeat.right => 3,
            },
            null => -1,
          };
    const cards = 24;
    return GestureDetector(
      key: const Key('deal-overlay'),
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(_deal.stop),
      child: AnimatedBuilder(
        animation: _deal,
        builder: (context, _) => Stack(
          children: [
            if (!isReduced)
              for (var k = 0; k < cards; k++) _flyingCard(k, cards, dealerSpot),
            Align(
              alignment: const Alignment(0, 0.35),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _caption(view),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Card [k] goes to the seat after the dealer, one card at a time round
  /// the table, landing then fading.
  Widget _flyingCard(int k, int cards, int dealerSpot) {
    final from = dealerSpot < 0 ? Alignment.center : _spots[dealerSpot];
    final seat = ((dealerSpot < 0 ? 0 : dealerSpot) + 1 + k) % 4;
    final start = 0.75 * k / cards;
    final t = ((_deal.value - start) / 0.2).clamp(0.0, 1.0);
    if (t == 0) return const SizedBox.shrink();
    final fade = _deal.value > 0.9 ? (1 - _deal.value) / 0.1 : 1.0;
    return Align(
      key: Key('dealt-card-$k'),
      alignment: Alignment.lerp(
        from,
        _spots[seat],
        Curves.easeOut.transform(t),
      )!,
      child: Opacity(
        opacity: fade.clamp(0.0, 1.0),
        child: Container(
          width: 28,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFF0D47A1),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.white, width: 1.5),
          ),
        ),
      ),
    );
  }
}

/// Counting aids the player switched on: the trump count, points taken
/// this hand, and every card with the played ones crossed off. Shown in
/// trick play, where the tricks to count from are known.
class _CountingAids extends StatelessWidget {
  const _CountingAids({required this.controller});
  final TableController controller;

  static const _failRanks = [Rank.ace, Rank.ten, Rank.king, Rank.nine];

  @override
  Widget build(BuildContext context) {
    final view = controller.view;
    final played = playedCards(view);
    if (played == null) return const SizedBox.shrink();
    const style = TextStyle(color: Colors.white, fontSize: 13);
    Widget row(Key key, InlineSpan label, List<Card> cards) => Padding(
      key: key,
      padding: const EdgeInsets.only(top: 2),
      child: Text.rich(
        TextSpan(
          children: [
            label,
            TextSpan(text: '  ', style: style),
            for (final c in cards)
              () {
                final isPlayed = played.contains(c);
                final cardStyle = style.copyWith(
                  color: isPlayed ? Colors.white38 : Colors.white,
                  decoration: isPlayed ? TextDecoration.lineThrough : null,
                  fontWeight: view.hand.contains(c)
                      ? FontWeight.bold
                      : FontWeight.normal,
                );
                return TextSpan(
                  children: [
                    TextSpan(text: rankText(c.rank), style: cardStyle),
                    feltSuit(c.suit, cardStyle, isDim: isPlayed),
                    TextSpan(text: ' ', style: cardStyle),
                  ],
                );
              }(),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (controller.showsTrumpCount)
            Text('Trump played: ${trumpPlayed(view)} of 14', style: style),
          if (controller.showsCardTracker) ...[
            row(
              const Key('tracker-trump'),
              const TextSpan(text: 'Trump', style: style),
              TrumpOrders.spitzer,
            ),
            for (final suit in const [Suit.clubs, Suit.spades, Suit.hearts])
              row(Key('tracker-${suit.name}'), feltSuit(suit, style), [
                for (final r in _failRanks) Card(suit, r),
              ]),
          ],
        ],
      ),
    );
  }
}

/// The countdown on the decision being timed; the player on the clock may
/// ask once for more time.
class _TurnClockBar extends StatelessWidget {
  const _TurnClockBar({required this.text, required this.onMoreTime});
  final String text;
  final VoidCallback? onMoreTime;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.timer_outlined, color: Colors.white70, size: 18),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white),
          ),
        ),
        if (onMoreTime != null) ...[
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: onMoreTime,
            child: const Text('More time'),
          ),
        ],
      ],
    ),
  );
}

/// The computer is playing for this player; one tap takes the seat back.
class _AwayBanner extends StatelessWidget {
  const _AwayBanner({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
    padding: const EdgeInsets.fromLTRB(10, 0, 2, 0),
    decoration: BoxDecoration(
      color: Colors.lightGreenAccent.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(8),
    ),
    // One line, whatever the screen: the table needs the room.
    child: Row(
      children: [
        const Icon(Icons.smart_toy_outlined, size: 18, color: Colors.black87),
        const SizedBox(width: 6),
        const Expanded(
          child: Text(
            'Computer playing for you',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.black87),
          ),
        ),
        TextButton(onPressed: onBack, child: const Text("I'm back")),
      ],
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(text, style: const TextStyle(color: Colors.black87)),
  );
}

/// Tells the table who can see every card, e.g. "Janice is observing".
String observingText(List<String> names) {
  final who = names.length == 1
      ? '${names.single} is'
      : '${names.sublist(0, names.length - 1).join(', ')} and '
            '${names.last} are';
  return '$who observing and can see every card.';
}

/// What seat 0 has done this hand, as an observer reads it.
String watchedNotes(PlayerViewDto v) {
  final notes = [
    if (v.isIDealer) 'dealer',
    if (v.isIStealer)
      'stole the blind'
    else if (v.isIRobbed)
      'picked (blind stolen)'
    else if (v.isIPicker)
      v.isIGoingAlone ? 'picker (alone)' : 'picker'
    else if (v.isIPartner)
      'partner (J♦)',
  ];
  return notes.join(', ');
}

String seatLabel(SeatedPlayer p, String name) {
  final notes = seatNotes(p);
  return '$name${notes.isEmpty ? '' : ' · $notes'}';
}

/// What a player has done this hand, e.g. "dealer, picker".
String seatNotes(SeatedPlayer p) {
  final notes = [
    if (p.isDealer) 'dealer',
    if (p.isStealer)
      'stole the blind'
    else if (p.isRobbed)
      'picked (blind stolen)'
    else if (p.isPicker)
      p.isPartnerCardBuried
          ? 'picked (buried J♦)'
          : p.isGoingAlone
          ? 'picked (chop)'
          : 'picker'
    else if (p.isPartner)
      'partner'
    else if (p.isPassed)
      'passed',
  ];
  return notes.join(', ');
}

String selfLabel(PlayerViewDto v) {
  final notes = selfNotes(v);
  return 'You${notes.isEmpty ? '' : ' · $notes'}';
}

/// What the viewer has done this hand, e.g. "you deal, you picked".
String selfNotes(PlayerViewDto v) {
  final notes = [
    if (v.isIDealer) 'you deal',
    if (v.isIStealer)
      'you stole the blind'
    else if (v.isIRobbed)
      'your blind was stolen'
    else if (v.isIPicker)
      v.isIGoingAlone ? 'you picked (alone)' : 'you picked'
    else if (v.isIPartner)
      'you are the partner (J♦)',
  ];
  return notes.join(', ');
}

class _TableArea extends StatelessWidget {
  const _TableArea({
    this.sweepAfter,
    this.piles = const {},
    this.showsPilePoints = false,
    this.showsPartner = true,
    required this.view,
    required this.nameOf,
    this.isObserving = false,
  });

  /// Whether the J♦ stays beside a revealed partner; off without helps.
  final bool showsPartner;
  final PlayerViewDto view;
  final String Function(PlayerId) nameOf;

  /// How long a finished trick stays before its cards go to the winner.
  final Duration? sweepAfter;

  /// Each player's trick pile, with its card points.
  final Map<PlayerId, int> piles;

  /// The player asked to see points this hand, on the piles.
  final bool showsPilePoints;

  int? _pileOf(PlayerId id) => piles[id];

  /// Watching from seat 0's chair: that seat is a player, not "You".
  final bool isObserving;

  SeatedPlayer _at(RelativeSeat seat) =>
      view.opponents.firstWhere((o) => o.seat == seat);

  /// The card the viewer has on the table, if any.
  Card? _myCard() => switch (view.phase) {
    TrickPlayPhaseViewDto p =>
      p.trick.where((c) => c.playerId == view.id).firstOrNull?.card,
    TrickResultPhaseViewDto p => p.cardPlayed,
    _ => null,
  };

  int? _total(PlayerId id) =>
      view.standings.where((s) => s.id == id).firstOrNull?.runningTotal;

  Widget _seat(RelativeSeat seat, double width) {
    final p = _at(seat);
    return _Seat(
      width: width,
      name: nameOf(p.id),
      total: _total(p.id),
      tokens: tokensForSeat(p, showsPartner: showsPartner),
      pile: _pileOf(p.id),
      showsPilePoints: showsPilePoints,
      isPassed: p.isPassed && showsPasses(view.phase),
      isToAct: p.isToAct,
      estimate: view.partnerEstimates
          .where((e) => e.playerId == p.id)
          .firstOrNull,
      oddsKey: Key('partner-odds-${p.id.value}'),
    );
  }

  TableSide _sideOf(PlayerId id) => id == view.id
      ? TableSide.me
      : switch (view.opponents.firstWhere((o) => o.id == id).seat) {
          RelativeSeat.left => TableSide.left,
          RelativeSeat.across => TableSide.across,
          RelativeSeat.right => TableSide.right,
        };

  Widget _center() {
    final phase = view.phase;
    final mine = _myCard();
    final picker = view.isIPicker
        ? view.id
        : view.opponents.where((o) => o.isPicker).firstOrNull?.id;
    return TrickCenter(
      cards: {
        TableSide.me: ?mine,
        for (final o in view.opponents) _sideOf(o.id): ?o.cardPlayed,
      },
      winner: phase is TrickResultPhaseViewDto
          ? _sideOf(phase.trickWinnerId)
          : null,
      sweepAfter: sweepAfter,
      isBlindShown: phase is PickPhaseViewDto,
      blindTo: phase is BuryPhaseViewDto && picker != null
          ? _sideOf(picker)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final phase = view.phase;
    if (phase is HandResultPhaseViewDto ||
        phase is LeasterResultPhaseViewDto ||
        phase is GameResultPhaseViewDto) {
      return _Scores(view: view, nameOf: nameOf, isObserving: isObserving);
    }
    // Seats keep a fixed size; only the space between them grows, and the
    // trick fits itself to that space.
    return LayoutBuilder(
      builder: (context, box) => _laidOut(_Seat.widthFor(box.maxWidth)),
    );
  }

  Widget _laidOut(double seatWidth) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Column(
        children: [
          _seat(RelativeSeat.across, seatWidth),
          Expanded(
            child: Row(
              children: [
                // On a short, wide screen the row can be lower than a seat:
                // the seat shrinks to fit rather than spill out.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _seat(RelativeSeat.left, seatWidth),
                ),
                Expanded(child: _center()),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _seat(RelativeSeat.right, seatWidth),
                ),
              ],
            ),
          ),
          _SeatName(
            name: isObserving ? nameOf(view.id) : 'You',
            total: _total(view.id),
            tokens: tokensForSelf(view),
            pile: _pileOf(view.id),
            showsPilePoints: showsPilePoints,
            isInline: true,
            bury: view.myBury,
            isToAct: view.isMyTurnToAct,
          ),
        ],
      ),
    );
  }
}

/// A name with its running total, and what the player did, small beneath.
class _SeatName extends StatelessWidget {
  const _SeatName({
    required this.name,
    required this.total,
    this.tokens = const [],
    this.pile,
    this.showsPilePoints = false,
    this.isPassed = false,
    this.isToAct = false,
    this.isInline = false,
    this.bury = const [],
  });

  /// The cards this player buried, to look at: only on the viewer's own
  /// seat, and only for the picker who buried them.
  final List<Card> bury;

  /// Name, tokens and pile on one line: the viewer's own seat, which has
  /// the width but not the height to spare.
  final bool isInline;
  final String name;
  final int? total;

  /// What the player is this hand: dealer, picker, and so on, drawn.
  final List<SeatToken> tokens;

  /// Card points in the player's trick pile; null before they take one.
  final int? pile;
  final bool showsPilePoints;
  final bool isPassed;

  /// The game waits on this player: their name glows.
  final bool isToAct;

  @override
  Widget build(BuildContext context) {
    final t = total;
    return AnimatedContainer(
      key: isToAct ? const Key('to-act') : null,
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: isToAct ? Colors.amberAccent : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isToAct ? Colors.amberAccent : Colors.transparent,
          width: 2,
        ),
        boxShadow: isToAct
            ? const [BoxShadow(color: Colors.amberAccent, blurRadius: 12)]
            : null,
      ),
      // Passed, while players are still picking: the name fades.
      child: Opacity(
        opacity: isPassed ? 0.5 : 1,
        child: _nameAndNotes(context, t),
      ),
    );
  }

  /// Seat tokens as big as the screen allows: smaller only on a very short
  /// one, where every pixel of height counts.
  static double _tokenSize(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 560 ? 36 : 44;

  Widget _nameAndNotes(BuildContext context, int? t) {
    final children = [
      // The score always shows; a long name gives way to it.
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isToAct ? Colors.black : Colors.white,
                fontSize: 15,
              ),
            ),
          ),
          if (t != null)
            Text(
              ' ${t > 0 ? '+$t' : '$t'}',
              style: TextStyle(
                // Dark on the glow, so it stays readable.
                color: isToAct ? const Color(0xFF8D4F00) : Colors.amberAccent,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
      if (tokens.isNotEmpty || pile != null || bury.isNotEmpty || isPassed)
        Padding(
          padding: isInline
              ? const EdgeInsets.only(left: 8)
              : const EdgeInsets.only(top: 3),
          // Big enough to read across the table; shrinks only if a seat
          // is too narrow for all of them.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TokenRow(tokens: tokens, size: _tokenSize(context)),
                if (pile case final points?)
                  Padding(
                    padding: const EdgeInsets.only(left: 6, right: 6),
                    child: TrickPile(
                      key: const Key('trick-pile'),
                      points: showsPilePoints ? points : null,
                    ),
                  ),
                if (bury.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 6, right: 6),
                    child: _BuryPile(bury: bury),
                  ),
              ],
            ),
          ),
        ),
    ];
    return isInline
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: children.first),
              ...children.skip(1),
            ],
          )
        : Column(mainAxisSize: MainAxisSize.min, children: children);
  }
}

class _Seat extends StatelessWidget {
  const _Seat({
    required this.width,
    required this.name,
    required this.total,
    required this.tokens,
    required this.pile,
    required this.showsPilePoints,
    required this.isPassed,
    required this.isToAct,
    required this.estimate,
    required this.oddsKey,
  });
  final String name;
  final int? total;
  final List<SeatToken> tokens;
  final int? pile;
  final bool showsPilePoints;
  final bool isPassed;
  final bool isToAct;
  final PartnerEstimateDto? estimate;
  final Key oddsKey;

  /// Wide enough for a name and its notes; narrower on a phone, so the
  /// middle of the table has room for the trick.
  static double widthFor(double tableWidth) => tableWidth < 600 ? 88 : 128;

  final double width;

  @override
  Widget build(BuildContext context) {
    final e = estimate;
    return SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SeatName(
            name: name,
            total: total,
            tokens: tokens,
            pile: pile,
            showsPilePoints: showsPilePoints,
            isPassed: isPassed,
            isToAct: isToAct,
          ),
          // A dial while it is in doubt; once known, the J♦ token (or
          // nothing) says it instead.
          // The seat's part in words, or while the partner is in doubt a
          // dial. A seat with a part is never in doubt, so they share one
          // line and the tokens above keep their size.
          SizedBox(
            height: 24,
            child: e == null || !isPartnerUncertain(e.percent)
                ? switch (seatRole(tokens, isPassed: isPassed)) {
                    final role? => FittedBox(
                      child: Text(
                        role,
                        key: const Key('seat-role'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    null => null,
                  }
                // Labelled, so the dial reads as a question.
                : GestureDetector(
                    onTap: () => _showEvidence(context, name, e),
                    child: FittedBox(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PartnerGauge(
                            key: oddsKey,
                            percent: e.percent,
                            onTap: () => _showEvidence(context, name, e),
                          ),
                          const SizedBox(width: 4),
                          const Text(
                            'Partner?',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// "Partner" once certain, otherwise the chance.
String partnerOddsLabel(PartnerEstimateDto estimate) =>
    switch (estimate.percent) {
      100 => 'Partner',
      0 => 'Not partner',
      final p => 'Partner? $p%',
    };

void _showEvidence(
  BuildContext context,
  String who,
  PartnerEstimateDto estimate,
) {
  showModalBottomSheet<void>(
    context: context,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '$who: ${partnerOddsLabel(estimate)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Text(
            "How likely this player is to hold the J♦, which makes them "
            "the picker's secret partner, judged from the cards played so "
            'far.',
          ),
          const SizedBox(height: 8),
          for (final line in estimate.evidence)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.search),
              title: Text(line),
            ),
        ],
      ),
    ),
  );
}

/// Tells the maintainer what a player thinks, with the game attached: a few
/// tags to tap, a comment, and one line saying what goes with it.
void _showFeedback(BuildContext context, TableController controller) {
  const tags = [
    'Computer played oddly',
    'Something broke',
    'Rules look wrong',
    'Confusing screen',
    'Idea',
  ];
  final chosen = <String>{};
  final comment = TextEditingController();
  final messenger = ScaffoldMessenger.of(context);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setState) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.viewInsetsOf(sheet).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Report a problem or idea',
              style: Theme.of(sheet).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text(
              'We\'ll see this hand just as you did, so there\'s no need to '
              'describe the cards. Just say what bothered you.',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in tags)
                  FilterChip(
                    label: Text(tag),
                    selected: chosen.contains(tag),
                    onSelected: (on) => setState(
                      () => on ? chosen.add(tag) : chosen.remove(tag),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: comment,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'What happened, or what would be better?',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sent with it: your view of the game, the latest moves, your '
              'settings and the app version.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () async {
                  Navigator.of(sheet).pop();
                  final id = await controller.sendFeedback(
                    tags: [
                      for (final t in tags)
                        if (chosen.contains(t)) t,
                    ],
                    comment: comment.text.trim(),
                  );
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        id == null
                            ? 'Could not send it. Please try again.'
                            : 'Thanks! It has been sent.',
                      ),
                    ),
                  );
                },
                child: const Text('Send'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// How long the player wants to look at each played card, and at each
/// finished trick: their own pace, chosen apart.
void _showPace(BuildContext context, TableController controller) {
  Widget choices<T>(
    String title,
    String key,
    List<(T, String)> options,
    T current,
    void Function(T) choose,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (value, label) in options)
            ChoiceChip(
              key: Key('$key-$label'),
              label: Text(label),
              selected: value == current,
              onSelected: (_) => choose(value),
            ),
        ],
      ),
      const SizedBox(height: 16),
    ],
  );
  showModalBottomSheet<void>(
    context: context,
    // As tall as it needs, and scrolling on a short screen.
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              choices<double>(
                'Time to see each card played',
                'card',
                const [
                  (0, 'None'),
                  (0.25, '¼ s'),
                  (0.5, '½ s'),
                  (1, '1 s'),
                  (1.5, '1½ s'),
                  (2, '2 s'),
                  (3, '3 s'),
                  (5, '5 s'),
                ],
                controller.cardSeconds,
                controller.setCardSeconds,
              ),
              choices<double?>(
                'Time to look at a finished trick',
                'trick',
                const [
                  (0.5, '½ s'),
                  (1, '1 s'),
                  (2, '2 s'),
                  (3, '3 s'),
                  (5, '5 s'),
                  (8, '8 s'),
                  (null, 'Until I tap'),
                ],
                controller.trickSeconds,
                controller.setTrickSeconds,
              ),
              choices<double>(
                'Time to watch a big moment (a pick, a chop, a steal, the '
                    'partner, a big trick)',
                'event',
                const [
                  (1, '1 s'),
                  (1.5, '1½ s'),
                  (2, '2 s'),
                  (3, '3 s'),
                  (4, '4 s'),
                  (5, '5 s'),
                ],
                controller.eventSeconds,
                controller.setEventSeconds,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void _showHistory(
  BuildContext context,
  PlayerId? me,
  String Function(PlayerId) nameOf,
  List<TakenTrickDto> history, {
  List<Card> bury = const [],
  bool isGuided = false,
}) {
  String who(PlayerId id) => id == me ? 'You' : nameOf(id);
  showModalBottomSheet<void>(
    context: context,
    // A pop-up opens outside the table, so it is told of the card guide.
    builder: (context) => CardGuideScope(
      isOn: isGuided,
      child: SafeArea(
        child: history.isEmpty && bury.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No tricks taken yet this hand.'),
              )
            : ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(12),
                children: [
                  if (bury.isNotEmpty)
                    ListTile(
                      title: const Text('You buried'),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 6,
                          children: [
                            for (final card in bury)
                              CardWidget(card, small: true),
                          ],
                        ),
                      ),
                    ),
                  for (final (i, trick) in history.indexed)
                    ListTile(
                      title: Text(
                        'Trick ${i + 1}: ${who(trick.winnerId)} took '
                        '${trick.points} points',
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 6,
                          children: [
                            for (final play in trick.plays)
                              Column(
                                children: [
                                  CardWidget(play.card, small: true),
                                  Text(
                                    who(play.playerId),
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    ),
  );
}

class _Scores extends StatelessWidget {
  const _Scores({
    required this.view,
    required this.nameOf,
    required this.isObserving,
  });
  final PlayerViewDto view;
  final String Function(PlayerId) nameOf;
  final bool isObserving;

  @override
  Widget build(BuildContext context) {
    final phase = view.phase;
    final scores = switch (phase) {
      HandResultPhaseViewDto p => p.results,
      LeasterResultPhaseViewDto p => p.results,
      GameResultPhaseViewDto p => p.standings,
      _ => const <PlayerScore>[],
    };
    final isGameOver = phase is GameResultPhaseViewDto;
    final top = scores.isEmpty
        ? 0
        : scores.map((s) => s.runningTotal).reduce((a, b) => a > b ? a : b);
    String name(PlayerScore s) => s.id == view.id
        ? (isObserving
              ? [
                  nameOf(view.id),
                  if (watchedNotes(view).isNotEmpty) watchedNotes(view),
                ].join(' · ')
              : selfLabel(view))
        : switch (view.opponents.where((o) => o.id == s.id).firstOrNull) {
            final seated? => seatLabel(seated, nameOf(s.id)),
            // Not in this hand: the dealer sitting it out.
            null => '${nameOf(s.id)} · sat out',
          };
    String signed(int n) => n > 0 ? '+$n' : '$n';
    // Scrolls rather than overflow when the screen is short.
    return Center(
      child: SingleChildScrollView(
        child: Container(
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isGameOver
                      ? 'Game over'
                      : phase is LeasterResultPhaseViewDto
                      ? 'Leaster result'
                      : 'Hand result',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                if (phase is LeasterResultPhaseViewDto) ...[
                  const SizedBox(height: 4),
                  Text(switch (phase.winnerId) {
                    null => 'Tied for fewest points: no payout.',
                    final w when w == view.id && !isObserving =>
                      'You win the Leaster!',
                    final w => '${nameOf(w)} wins the Leaster.',
                  }),
                  const SizedBox(height: 8),
                  const Text('The blind was:'),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final card in phase.blind)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: CardWidget(card, small: true),
                        ),
                    ],
                  ),
                ],
                if (phase is HandResultPhaseViewDto) ...[
                  const SizedBox(height: 4),
                  // A sweep, or a shut-out, is told by tricks: a trick
                  // worth nothing still counts.
                  Text(switch (phase.pickingSideTricks) {
                    TricksTaken.all => 'The picking side took all the tricks.',
                    TricksTaken.none => 'The picking side took no tricks.',
                    TricksTaken.some =>
                      'The picking side took ${phase.pickingSideCardPoints} '
                          'card points.',
                  }),
                  if (phase.isNoTrickPenalty)
                    const Text(
                      'The picker took no trick: they pay everyone the penalty.',
                    ),
                  if (phase.isTiedHand)
                    const Text('60/60: a round of doubles follows.'),
                ],
                if (phase is GameResultPhaseViewDto &&
                    phase.endedOnPassedOutHand)
                  const Text('The final hand was passed out.'),
                const SizedBox(height: 12),
                DataTable(
                  dataRowMinHeight: 36,
                  dataRowMaxHeight: 40,
                  headingRowHeight: 40,
                  columns: [
                    const DataColumn(label: Text('Player')),
                    if (!isGameOver)
                      const DataColumn(label: Text('Hand'), numeric: true),
                    const DataColumn(label: Text('Total'), numeric: true),
                  ],
                  rows: [
                    for (final s in scores)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(
                              '${name(s)}'
                              '${isGameOver && s.runningTotal == top ? '  🏆' : ''}',
                            ),
                          ),
                          if (!isGameOver) DataCell(Text(signed(s.handPoints))),
                          DataCell(Text(signed(s.runningTotal))),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionPanel extends StatelessWidget {
  const _ActionPanel({required this.controller});
  final TableController controller;

  @override
  Widget build(BuildContext context) {
    final view = controller.view;
    // An observer watches from seat 0's chair but is never that player.
    final id = view.id;
    final me = controller.isWatching ? null : id;
    final myTurn = view.isMyTurnToAct;
    final (String prompt, List<Widget> buttons) = switch (view.phase) {
      _ when controller.doubted != null => _doubt(controller.doubted!),
      PickPhaseViewDto() when myTurn => (
        'Would you like to pick?',
        [
          _button('Pick', () => controller.act(PickCommandDto(id))),
          _button('Pass', () => controller.act(PassCommandDto(id))),
        ],
      ),
      BuryPhaseViewDto p when myTurn => _bury(p),
      StealPhaseViewDto() when myTurn => (
        'Steal the blind? You would play alone against everyone, without '
            'seeing it.',
        [
          _button('Steal', () => controller.act(StealCommandDto(id))),
          _button('Decline', () => controller.act(DeclineStealCommandDto(id))),
        ],
      ),
      TrickPlayPhaseViewDto() when myTurn => (
        'Your turn: tap a card to play it.',
        <Widget>[],
      ),
      TrickResultPhaseViewDto p => (
        switch (p.layingDownId) {
          final PlayerId down when down == me =>
            'You lay down: you will win all remaining tricks.',
          final PlayerId down =>
            '${controller.nameOf(down)} lays down and will win all '
                'remaining tricks.',
          null =>
            p.trickWinnerId == me
                ? 'You take the trick!'
                : '${controller.nameOf(p.trickWinnerId)} takes the trick.',
        },
        [
          if (controller.isPausedAfterTrick)
            _button('Continue', controller.proceed),
        ],
      ),
      AllPassPhaseViewDto p => (
        p.isRedealDoubles
            ? 'Everyone passed — redealing as a doubles hand.'
            : 'Everyone passed — the hand is scrapped and redealt.',
        <Widget>[],
      ),
      LeasterResultPhaseViewDto() => (
        '',
        [_button('Next hand', controller.proceed), ..._report(context)],
      ),
      HandResultPhaseViewDto() => (
        '',
        [_button('Next hand', controller.proceed), ..._report(context)],
      ),
      GameResultPhaseViewDto() => (
        'Thanks for playing!',
        [
          _button('Back to the lobby', () => Navigator.of(context).maybePop()),
          ..._report(context),
        ],
      ),
      // The glow on the seat says who the game waits on.
      _ => ('', <Widget>[]),
    };
    if (prompt.isEmpty && buttons.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          if (prompt.isNotEmpty)
            Text(
              prompt,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
          const SizedBox(height: 6),
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: buttons),
        ],
      ),
    );
  }

  /// The hint would do something else. It isn't shown (the Hint button is
  /// there for that), so the player can find it themselves.
  (String, List<Widget>) _doubt(CommandDto move) {
    final (String about, String go) = switch (move) {
      PlayCardCommandDto(:final card) => ('about the ${card.label}', 'Play it'),
      BuryCommandDto(chop: true) => ('about going alone', 'Go alone'),
      BuryCommandDto() => ('about burying these two', 'Bury them'),
      PickCommandDto() => ('you want to pick', 'Pick'),
      PassCommandDto() => ('you want to pass', 'Pass'),
      StealCommandDto() => ('you want to steal', 'Steal'),
      DeclineStealCommandDto() => ('you want to decline', 'Decline'),
    };
    return (
      'Are you sure $about? The hint differs.',
      [
        _button('Think again', controller.thinkAgain),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          onPressed: controller.playDoubted,
          child: Text(go),
        ),
      ],
    );
  }

  /// Asked when the hand is over: an odd play is still fresh, and nothing
  /// is waiting on the player.
  List<Widget> _report(BuildContext context) => [
    if (controller.feedback != null)
      TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: Colors.white),
        icon: const Icon(Icons.flag_outlined),
        label: const Text('Report this hand'),
        onPressed: () => _showFeedback(context, controller),
      ),
  ];

  (String, List<Widget>) _bury(BuryPhaseViewDto phase) {
    final selected = controller.burySelection.toList();
    final ready = selected.length == 2;
    final needsAnnouncing = selected.any(phase.announcedBuryCards.contains);
    BuryCommandDto bury({required bool alone}) => BuryCommandDto(
      playerId: controller.view.id,
      cards: selected,
      chop: alone,
    );
    return (
      ready
          ? needsAnnouncing
                ? 'Burying the J♦ means going alone, announced to the table.'
                : 'Bury these two?'
          : 'Choose two cards to bury (${selected.length}/2).',
      [
        if (ready && needsAnnouncing)
          _button('Bury and announce', () => controller.act(bury(alone: true))),
        if (ready && !needsAnnouncing)
          _button('Bury', () => controller.act(bury(alone: false))),
        if (ready && !needsAnnouncing && phase.isChopAllowed)
          _button(
            'Bury and chop (go alone)',
            () => controller.act(bury(alone: true)),
          ),
      ],
    );
  }

  Widget _button(String label, VoidCallback onPressed) =>
      FilledButton(onPressed: onPressed, child: Text(label));
}

/// Every hand, the blind and the bury, face up: what an observer sees in
/// place of a hand of their own.
class _Revealed extends StatelessWidget {
  const _Revealed({required this.revealed, required this.nameOf, this.hidden});
  final RevealedCardsDto revealed;
  final String Function(PlayerId) nameOf;

  /// A hand to leave out: the viewer's own, shown as their hand instead.
  final PlayerId? hidden;

  Widget _row(Key key, String label, List<Card> cards, {bool toAct = false}) =>
      Padding(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Row(
          children: [
            SizedBox(
              width: 96,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: toAct ? Colors.amberAccent : Colors.white,
                  fontWeight: toAct ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final c in cards)
                      Padding(
                        padding: const EdgeInsets.only(right: 3),
                        child: CardWidget(c, width: 30),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final hand in revealed.hands)
        if (hand.playerId != hidden)
          _row(
            Key('revealed-hand-${hand.playerId.value}'),
            nameOf(hand.playerId),
            hand.cards,
            toAct: hand.playerId == revealed.actingId,
          ),
      if (revealed.blind.isNotEmpty)
        _row(const Key('revealed-blind'), 'Blind', revealed.blind),
      if (revealed.buried.isNotEmpty)
        _row(const Key('revealed-bury'), 'Buried', revealed.buried),
    ],
  );
}

class _Hand extends StatelessWidget {
  const _Hand({required this.controller});
  final TableController controller;

  @override
  Widget build(BuildContext context) {
    final view = controller.view;
    final phase = view.phase;
    final myTurn = view.isMyTurnToAct;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Fit the whole hand on a phone screen: up to eight cards in a row.
        final count = view.hand.isEmpty ? 1 : view.hand.length;
        // As big as the width allows, up to a seventh of the screen's
        // height (a ninth on a short screen), so the table above keeps its
        // share.
        final screenHeight = MediaQuery.sizeOf(context).height;
        final tallest = screenHeight / (screenHeight < 700 ? 9 : 7);
        final width = ((constraints.maxWidth - 24) / count - 6).clamp(
          40.0,
          tallest < 56 ? 56.0 : (tallest > 120 ? 120.0 : tallest),
        );
        Widget card(Card card) => switch (phase) {
          BuryPhaseViewDto() when myTurn => CardWidget(
            card,
            width: width,
            selected: controller.burySelection.contains(card),
            onTap: () => controller.toggleBury(card),
          ),
          // Every card looks playable: following suit is the player's job.
          TrickPlayPhaseViewDto p when myTurn => CardWidget(
            card,
            width: width,
            enabled: !controller.isIllegalDimmed || p.legalCards.contains(card),
            isLifted: controller.showsLegalCards && p.legalCards.contains(card),
            onTap: () => controller.play(card),
          ),
          _ => CardWidget(card, width: width),
        };
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final c in view.hand)
                Padding(
                  key: ValueKey(c.label),
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Shake(
                    count: controller.refusedCard == c
                        ? controller.refusals
                        : 0,
                    child: card(c),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The picker's own bury, face down beside their name: tap to look.
class _BuryPile extends StatelessWidget {
  const _BuryPile({required this.bury});
  final List<Card> bury;

  @override
  Widget build(BuildContext context) {
    final isGuided = CardGuideScope.of(context);
    return Tooltip(
      message: 'What you buried',
      child: InkWell(
        key: const Key('my-bury'),
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('You buried'),
            content: Wrap(
              spacing: 8,
              children: [
                for (final card in bury)
                  CardGuideScope(isOn: isGuided, child: CardWidget(card)),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        ),
        child: SizedBox(
          width: 30,
          height: 32,
          child: Stack(
            children: [
              for (final dx in const [0.0, 8.0])
                Positioned(
                  left: dx,
                  top: 2,
                  child: Container(
                    width: 20,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D47A1),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
