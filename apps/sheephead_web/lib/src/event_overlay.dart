import 'dart:math' as math;

import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'seat_tokens.dart';
import 'symbol_fonts.dart';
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
              // the token goes to its player. A big trick barely darkens it,
              // so the trick's cards can still be read.
              final dim =
                  (event.kind == TableEventKind.bigTrick ? 0.15 : 0.6) *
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
        key: const Key('table-event-opacity'),
        // A big trick's coin is see-through: the cards under it show.
        opacity:
            (1 - leave * 0.6).clamp(0, 1) *
            (event.kind == TableEventKind.bigTrick ? 0.5 : 1),
        // A going-alone moment is acted out first, then its token flies.
        child: switch (t < 0.7 ? event.kind : null) {
          TableEventKind.chopped => ChopScene(
            key: const Key('chop-scene'),
            progress: t / 0.7,
            size: big * 1.4,
          ),
          TableEventKind.stole => _Scene(
            key: const Key('steal-scene'),
            painter: _StealPainter(t / 0.7),
            size: big * 1.4,
          ),
          TableEventKind.buriedJack => _Scene(
            key: const Key('bury-scene'),
            painter: _BuryPainter(t / 0.7),
            size: big * 1.4,
          ),
          _ => Transform.scale(
            scale: grow * (1 - leave * 0.75),
            child: _token(event, big),
          ),
        },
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

/// A moment acted out by [painter], in a square of [size].
class _Scene extends StatelessWidget {
  const _Scene({super.key, required this.painter, required this.size});
  final CustomPainter painter;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: painter);
}

double _between(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

/// Two cards face down: the blind, its top-left corner at [at].
void _paintBlind(Canvas canvas, Offset at, double w) {
  final h = w * 1.4;
  for (final o in [at, at + Offset(w * 0.55, -h * 0.2)]) {
    final card = RRect.fromRectAndRadius(
      o & Size(w, h),
      Radius.circular(w * 0.1),
    );
    canvas.drawRRect(card, Paint()..color = const Color(0xFF0D47A1));
    canvas.drawRRect(
      card,
      Paint()
        ..color = const Color(0xFFFFC107)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.1,
    );
  }
}

/// A steal, acted out: a shepherd's crook drops in flat, curls round the
/// blind, and drags it away.
class _StealPainter extends CustomPainter {
  _StealPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final w = s * 0.2;
    // The crook drops in from above round the blind's near edge, catches,
    // then pulls.
    final reach = Curves.easeOut.transform(_between(t, 0, 0.35));
    final pull = Curves.easeIn.transform(_between(t, 0.5, 1));
    final fade = 1 - _between(t, 0.8, 1);
    final drag = s * 0.7 * pull;
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Color.fromRGBO(0, 0, 0, fade),
    );
    // A little jolt as the hook catches.
    final jolt = math.sin(_between(t, 0.35, 0.5) * math.pi) * s * 0.02;
    _paintBlind(canvas, Offset(s * 0.3 + drag + jolt, s * 0.36), w);
    final hookX = s * 0.28 + drag + jolt;
    final y = s * 0.74 - s * 0.9 * (1 - reach);
    final path = Path()
      ..moveTo(hookX + s * 0.75, y)
      ..lineTo(hookX, y)
      ..arcToPoint(
        Offset(hookX, y - s * 0.3),
        radius: Radius.circular(s * 0.15),
        largeArc: true,
      )
      ..lineTo(hookX + s * 0.06, y - s * 0.3);
    for (final (color, width) in [
      (const Color(0xFF3E2723), s * 0.07),
      (const Color(0xFFA1693A), s * 0.045),
    ]) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StealPainter old) => old.t != t;
}

/// A buried J♦, acted out: the card drops into the ground, sinks out of
/// sight, and earth is thrown up over it.
class _BuryPainter extends CustomPainter {
  _BuryPainter(this.t);
  final double t;

  static const _earth = Color(0xFF6D4C41);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final ground = s * 0.7;
    final w = s * 0.3;
    final h = w * 1.4;
    // Falls to the ground, then sinks, wobbling a little as it goes.
    final fall = Curves.bounceOut.transform(_between(t, 0, 0.3));
    final sink = Curves.easeIn.transform(_between(t, 0.35, 0.75));
    final top =
        -h + (ground - h * 0.6 + h) * fall + h * 0.6 * sink + h * 0.1 * sink;
    final wobble = math.sin(t * 40) * 0.05 * sink * (1 - sink);
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, s, ground));
    canvas.translate(s / 2, top + h / 2);
    canvas.rotate(wobble);
    final card = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      Radius.circular(w * 0.1),
    );
    canvas.drawRRect(card, Paint()..color = Colors.white);
    canvas.drawRRect(
      card,
      Paint()
        ..color = Colors.black38
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.04,
    );
    final text = TextPainter(
      text: TextSpan(
        text: 'J♦',
        style: TextStyle(
          color: const Color(0xFFC62828),
          fontSize: w * 0.5,
          fontWeight: FontWeight.w900,
          fontFamilyFallback: symbolFonts,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
    canvas.restore();
    // The mound, growing as the card goes under.
    final mound = s * (0.08 + 0.08 * sink);
    canvas.drawPath(
      Path()
        ..moveTo(s * 0.1, ground + s * 0.04)
        ..quadraticBezierTo(
          s / 2,
          ground - mound * 1.6,
          s * 0.9,
          ground + s * 0.04,
        )
        ..close(),
      Paint()..color = _earth,
    );
    // Clods of earth thrown up, arcing back down.
    final throw_ = _between(t, 0.4, 0.95);
    if (throw_ > 0 && throw_ < 1) {
      for (var i = 0; i < 7; i++) {
        final side = i.isEven ? 1 : -1;
        final spread = (0.08 + 0.05 * i) * side;
        final x = s / 2 + s * spread * throw_ * 1.6;
        final y =
            ground - s * 0.35 * math.sin(throw_ * math.pi) * (0.6 + 0.08 * i);
        canvas.drawCircle(
          Offset(x, y),
          s * (0.022 + 0.004 * (i % 3)),
          Paint()..color = _earth,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BuryPainter old) => old.t != t;
}
