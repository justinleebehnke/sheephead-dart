import 'dart:math' as math;

import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'seat_tokens.dart';
import 'table_controller.dart';
import 'table_events.dart';

/// Shows each big moment of a hand: its token grows large in the middle of
/// the table, holds, then flies to the player it belongs to and shrinks
/// into their seat. A big trick shows its points going to the winner.
class EventOverlay extends StatefulWidget {
  const EventOverlay({super.key, required this.controller});
  final TableController controller;

  @override
  State<EventOverlay> createState() => _EventOverlayState();
}

class _EventOverlayState extends State<EventOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _show;
  int _shownEvent = 0;
  TableEvent? _event;
  PlayerViewDto? _view;

  @override
  void initState() {
    super.initState();
    // Made now, not on first use: a table can close before any event.
    _show =
        AnimationController(
          vsync: this,
          duration: const Duration(
            milliseconds: TableController.defaultEventMilliseconds,
          ),
        )..addStatusListener((s) {
          if (s == AnimationStatus.completed) setState(() {});
        });
    // An event from before this screen opened is not replayed.
    _shownEvent = widget.controller.eventNumber;
  }

  @override
  void didUpdateWidget(EventOverlay old) {
    super.didUpdateWidget(old);
    final number = widget.controller.eventNumber;
    if (number == _shownEvent) return;
    _shownEvent = number;
    _event = widget.controller.lastEvent;
    _view = widget.controller.view;
    // The player's chosen time, a little under the table's hold, so the
    // moment ends before play goes on.
    final ms = widget.controller.eventMilliseconds - 200;
    _show.duration = Duration(milliseconds: ms < 300 ? 300 : ms);
    _show.forward(from: 0);
  }

  @override
  void dispose() {
    _show.dispose();
    super.dispose();
  }

  /// Where a player sits on screen.
  Alignment _seatOf(PlayerId id, PlayerViewDto view) {
    if (id == view.id) return const Alignment(0, 0.8);
    return switch (view.opponents.where((o) => o.id == id).firstOrNull?.seat) {
      RelativeSeat.left => const Alignment(-0.85, 0),
      RelativeSeat.across => const Alignment(0, -0.8),
      RelativeSeat.right => const Alignment(0.85, 0),
      null => Alignment.center,
    };
  }

  Widget _token(TableEvent event, double size) => switch (event.kind) {
    TableEventKind.picked => TokenIcon(SeatToken.picker, size: size),
    TableEventKind.chopped => TokenIcon(SeatToken.chopped, size: size),
    TableEventKind.buriedJack => TokenIcon(SeatToken.buriedJack, size: size),
    TableEventKind.partnerRevealed => TokenIcon(SeatToken.partner, size: size),
    TableEventKind.stole => TokenIcon(SeatToken.stole, size: size),
    TableEventKind.bigTrick => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFFFFC107),
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 12)],
      ),
      child: Text(
        '+${event.points}',
        style: TextStyle(
          color: Colors.black87,
          fontSize: size * 0.34,
          fontWeight: FontWeight.w900,
        ),
      ),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final event = _event;
    final view = _view;
    if (event == null || view == null || !_show.isAnimating) {
      return const SizedBox.shrink();
    }
    if (MediaQuery.of(context).disableAnimations) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) {
          final big = (box.biggest.shortestSide * 0.38).clamp(80.0, 200.0);
          final seat = _seatOf(event.who, view);
          return AnimatedBuilder(
            animation: _show,
            builder: (context, _) {
              final t = _show.value;
              // In: grow with a bounce. Hold. Out: fly to the seat, shrink.
              final grow = Curves.elasticOut.transform((t / 0.3).clamp(0, 1));
              final leave = Curves.easeIn.transform(
                ((t - 0.7) / 0.3).clamp(0, 1),
              );
              // The table darkens behind the moment, and lightens again as
              // the token goes to its player.
              final dim =
                  0.6 *
                  (t / 0.15).clamp(0.0, 1.0) *
                  (1 - ((t - 0.75) / 0.25).clamp(0.0, 1.0));
              return Stack(
                children: [
                  Positioned.fill(
                    child: ColoredBox(
                      key: const Key('event-dim'),
                      color: Color.fromRGBO(0, 0, 0, dim),
                    ),
                  ),
                  _moment(event, seat, big, t, grow, leave),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _moment(
    TableEvent event,
    Alignment seat,
    double big,
    double t,
    double grow,
    double leave,
  ) {
    return Align(
      key: const Key('table-event'),
      alignment: Alignment.lerp(Alignment.center, seat, leave)!,
      child: Opacity(
        opacity: (1 - leave * 0.6).clamp(0, 1),
        child: event.kind == TableEventKind.chopped && t < 0.7
            // A chop is acted out first, then its token flies.
            ? ChopScene(
                key: const Key('chop-scene'),
                progress: t / 0.7,
                size: big * 1.4,
              )
            : Transform.scale(
                scale: grow * (1 - leave * 0.75),
                child: _token(event, big),
              ),
      ),
    );
  }
}

/// The chop, acted out: an axe swings down onto the J♦, which splits in
/// two. [progress] runs from 0 to 1.
class ChopScene extends StatelessWidget {
  const ChopScene({super.key, required this.progress, required this.size});
  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _ChopPainter(progress));
}

class _ChopPainter extends CustomPainter {
  _ChopPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    double between(double from, double to) =>
        ((t - from) / (to - from)).clamp(0.0, 1.0);
    // The card splits once the axe lands.
    final split = Curves.easeOut.transform(between(0.4, 0.65));
    final cardWidth = s * 0.42;
    paintSplitJack(
      canvas,
      Offset((s - cardWidth) / 2, s * 0.32),
      cardWidth,
      gap: cardWidth * 0.45 * split,
      tilt: 0.3 * split,
    );
    // The axe, blade down: raised above the card and tilted back, it drops
    // onto the card's top edge at the tear; gone once it has.
    final swing = Curves.easeIn.transform(between(0.1, 0.4));
    final fade = 1 - between(0.6, 0.8);
    if (fade <= 0) return;
    final a = s * 0.62;
    final cardTop = s * 0.32;
    final strike = Offset(s / 2, cardTop + cardWidth * 0.18);
    final raised = Offset(s * 0.64, s * 0.1);
    final edge = Offset.lerp(raised, strike, swing)!;
    final turn = -math.pi / 2 - 0.5 * (1 - swing);
    // Where the cutting edge sits in the axe's own box, from its centre,
    // once turned: so the edge, not the box, lands on the card.
    final fromCentre = Offset(-0.35 * a, -0.28 * a);
    final turned = Offset(
      fromCentre.dx * math.cos(turn) - fromCentre.dy * math.sin(turn),
      fromCentre.dx * math.sin(turn) + fromCentre.dy * math.cos(turn),
    );
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Color.fromRGBO(0, 0, 0, fade),
    );
    canvas.translate(edge.dx - turned.dx, edge.dy - turned.dy);
    canvas.rotate(turn);
    canvas.translate(-a / 2, -a / 2);
    paintAxe(canvas, a);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChopPainter old) => old.t != t;
}
