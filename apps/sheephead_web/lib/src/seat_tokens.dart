import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'symbol_fonts.dart';

/// A token beside a player's name, like the objects in front of a player
/// at a real table. Drawn, never written; tap one, or open the key, for
/// what it means.
enum SeatToken {
  dealer('Dealer'),
  picker('Picked the blind', role: 'Picker'),
  partner('Partner: holds the J♦', role: 'Partner'),
  chopped('Picked and chopped: going alone', role: 'Picker · alone'),
  buriedJack('Picked and buried the J♦: going alone', role: 'Picker · alone'),
  stole('Stole the blind: going alone', role: 'Stole · alone'),
  robbed('Picked, but the blind was stolen', role: 'Robbed');

  const SeatToken(this.meaning, {this.role});
  final String meaning;

  /// The seat's part in the hand, in a word or two, written under the
  /// name so nobody has to remember who picked; null for the dealer, whose
  /// chip is already familiar.
  final String? role;
}

/// What a seat says under its name: "Passed" while players pick, otherwise
/// its part in the hand (picker first), or null.
String? seatRole(List<SeatToken> tokens, {required bool isPassed}) {
  if (isPassed) return 'Passed';
  final roles = [
    for (final t in tokens)
      if (t.role != null) t.role!,
  ];
  return roles.isEmpty ? null : roles.join(' · ');
}

/// What another player's seat shows. Without [showsPartner], the J♦ is
/// not kept beside a revealed partner: the player remembers it, as at a
/// real table.
List<SeatToken> tokensForSeat(SeatedPlayer p, {bool showsPartner = true}) => [
  if (p.isDealer) SeatToken.dealer,
  if (p.isStealer)
    SeatToken.stole
  else if (p.isRobbed)
    SeatToken.robbed
  else if (p.isPicker)
    p.isPartnerCardBuried
        ? SeatToken.buriedJack
        : p.isGoingAlone
        ? SeatToken.chopped
        : SeatToken.picker,
  // A picker who turned out to hold the J♦: their own partner, shown so.
  if (showsPartner && p.isPicker && p.isHoldingPartnerCard) SeatToken.partner,
  if (showsPartner && !p.isPicker && p.isPartner) SeatToken.partner,
];

/// What the viewer's own seat shows.
List<SeatToken> tokensForSelf(PlayerViewDto v) => [
  if (v.isIDealer) SeatToken.dealer,
  if (v.isIStealer)
    SeatToken.stole
  else if (v.isIRobbed)
    SeatToken.robbed
  else if (v.isIPicker)
    v.isIPartnerCardBuried
        ? SeatToken.buriedJack
        : v.isIGoingAlone
        ? SeatToken.chopped
        : SeatToken.picker,
  if (v.isIPartner || (v.isIPicker && !v.isIRobbed && _heldByMe(v)))
    SeatToken.partner,
];

const _jackOfDiamonds = Card(Suit.diamonds, Rank.jack);

/// This player holds the J♦, or has played it this hand.
bool _heldByMe(PlayerViewDto v) {
  final phase = v.phase;
  final played = switch (phase) {
    TrickPlayPhaseViewDto(:final history, :final trick) => [
      for (final t in history) ...t.plays,
      ...trick,
    ],
    _ => const <PlayedCardDto>[],
  };
  return v.hand.contains(_jackOfDiamonds) ||
      played.any((p) => p.playerId == v.id && p.card == _jackOfDiamonds);
}

/// A seat's tokens in a row; tap one to see what it means.
class TokenRow extends StatelessWidget {
  const TokenRow({super.key, required this.tokens, this.size = 22});
  final List<SeatToken> tokens;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final token in tokens)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Tooltip(
            message: token.meaning,
            triggerMode: TooltipTriggerMode.tap,
            child: TokenIcon(token, size: size),
          ),
        ),
    ],
  );
}

/// Every token and what it means.
void showTokenKey(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          Text('Key', style: Theme.of(context).textTheme.titleMedium),
          for (final token in SeatToken.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B5E20),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: TokenIcon(token, size: 32),
              ),
              title: Text(token.meaning),
            ),
        ],
      ),
    ),
  );
}

/// One token, drawn.
class TokenIcon extends StatelessWidget {
  const TokenIcon(this.token, {super.key, this.size = 22});
  final SeatToken token;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: token.meaning,
    child: CustomPaint(size: Size.square(size), painter: _TokenPainter(token)),
  );
}

class _TokenPainter extends CustomPainter {
  _TokenPainter(this.token);
  final SeatToken token;

  static const _blue = Color(0xFF0D47A1);
  static const _gold = Color(0xFFFFC107);
  static const _red = Color(0xFFC62828);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    switch (token) {
      case SeatToken.dealer:
        _dealer(canvas, s);
      case SeatToken.picker:
        _blind(canvas, s);
      case SeatToken.partner:
        _jack(canvas, s, Offset(s * 0.2, s * 0.08), s * 0.6);
      case SeatToken.chopped:
        // Going alone from the start: the little blind on a bright disc,
        // with what made it so.
        _disc(canvas, s);
        _littleBlind(canvas, s);
        canvas.save();
        canvas.translate(s / 2, s / 2);
        canvas.rotate(0.35);
        canvas.translate(-s * 0.24, -s * 0.36);
        paintAxe(canvas, s * 0.62);
        canvas.restore();
      case SeatToken.buriedJack:
        _disc(canvas, s);
        _littleBlind(canvas, s);
        _buried(canvas, s);
      case SeatToken.stole:
        _disc(canvas, s);
        // The blind sits a little right and up, for the crook to curl round.
        canvas.save();
        canvas.translate(s * 0.14, -s * 0.06);
        _littleBlind(canvas, s);
        canvas.restore();
        _crook(canvas, s);
      case SeatToken.robbed:
        _blind(canvas, s, isDotted: true);
    }
  }

  void _dealer(Canvas canvas, double s) {
    final c = Offset(s / 2, s / 2);
    canvas.drawCircle(c, s * 0.46, Paint()..color = Colors.white);
    canvas.drawCircle(
      c,
      s * 0.46,
      Paint()
        ..color = Colors.black87
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.07,
    );
    final text = TextPainter(
      text: TextSpan(
        text: 'D',
        style: TextStyle(
          color: Colors.black87,
          fontSize: s * 0.55,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, c - Offset(text.width / 2, text.height / 2));
  }

  /// The blind: two cards, face down. Dotted and empty once stolen.
  void _blind(
    Canvas canvas,
    double s, {
    double scale = 1,
    bool isDotted = false,
  }) {
    final w = s * 0.46 * scale;
    final h = s * 0.66 * scale;
    for (final origin in [
      Offset(s * 0.06, s * 0.26),
      Offset(s * 0.06 + w * 0.55, s * 0.26 - h * 0.25),
    ]) {
      final card = RRect.fromRectAndRadius(
        origin & Size(w, h),
        Radius.circular(s * 0.06),
      );
      if (isDotted) {
        _dotted(canvas, card, s);
      } else {
        canvas.drawRRect(card, Paint()..color = _blue);
        canvas.drawRRect(
          card,
          Paint()
            ..color = _gold
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.06,
        );
      }
    }
  }

  void _dotted(Canvas canvas, RRect card, double s) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.06;
    final dash = s * 0.07;
    for (final metric in (Path()..addRRect(card)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash * 2) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
  }

  void _jack(Canvas canvas, double s, Offset origin, double w) {
    final card = RRect.fromRectAndRadius(
      origin & Size(w, w * 1.4),
      Radius.circular(s * 0.06),
    );
    canvas.drawRRect(card, Paint()..color = Colors.white);
    canvas.drawRRect(
      card,
      Paint()
        ..color = Colors.black26
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.03,
    );
    final text = TextPainter(
      text: TextSpan(
        text: 'J♦',
        style: TextStyle(
          color: _red,
          fontSize: w * 0.5,
          fontWeight: FontWeight.w900,
          fontFamilyFallback: symbolFonts,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, card.center - Offset(text.width / 2, text.height / 2));
  }

  /// The J♦, half under a mound of earth: buried, and the table told.
  void _buried(Canvas canvas, double s) {
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, s, s * 0.66));
    _jack(canvas, s, Offset(s * 0.5, s * 0.24), s * 0.3);
    canvas.restore();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.4, s * 0.62, s * 0.46, s * 0.14),
        Radius.circular(s * 0.07),
      ),
      Paint()..color = const Color(0xFF6D4C41),
    );
  }

  /// The little blind, low on the left of a disc: picked.
  void _littleBlind(Canvas canvas, double s) {
    canvas.save();
    canvas.translate(s * 0.06, s * 0.2);
    _blind(canvas, s, scale: 0.55);
    canvas.restore();
  }

  /// A white disc with a red ring: a going-alone token, bright on the felt.
  void _disc(Canvas canvas, double s) {
    final c = Offset(s / 2, s / 2);
    canvas.drawCircle(c, s * 0.48, Paint()..color = Colors.white);
    canvas.drawCircle(
      c,
      s * 0.48,
      Paint()
        ..color = _red
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.08,
    );
  }

  /// A shepherd's crook dragging the blind away: stolen.
  void _crook(Canvas canvas, double s) {
    final path = Path()
      // Lying flat, its curl round the blind's far side, dragging it off.
      ..moveTo(s * 0.8, s * 0.78)
      ..lineTo(s * 0.27, s * 0.78)
      ..arcToPoint(
        Offset(s * 0.27, s * 0.48),
        radius: Radius.circular(s * 0.15),
        largeArc: true,
      )
      ..lineTo(s * 0.33, s * 0.48);
    for (final (color, width) in [
      (const Color(0xFF3E2723), s * 0.13),
      (const Color(0xFFA1693A), s * 0.08),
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
  }

  @override
  bool shouldRepaint(_TokenPainter old) => old.token != token;
}

/// A player's pile of tricks taken this hand, face down, like the pile in
/// front of a player at a real table; with [points] on it when the player
/// has asked to see points this hand.
class TrickPile extends StatelessWidget {
  const TrickPile({super.key, this.points, this.size = 36});
  final int? points;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = points;
    return Semantics(
      label: p == null ? 'Tricks taken' : 'Tricks taken: $p points',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            CustomPaint(size: Size.square(size), painter: _PilePainter()),
            if (p != null)
              Positioned(
                right: -size * 0.12,
                bottom: -size * 0.08,
                child: Container(
                  key: const Key('pile-points'),
                  constraints: BoxConstraints(minWidth: size * 0.56),
                  padding: EdgeInsets.symmetric(horizontal: size * 0.08),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(size * 0.3),
                    border: Border.all(color: Colors.black54),
                  ),
                  child: Text(
                    '$p',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: size * 0.36,
                      fontWeight: FontWeight.w900,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PilePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    // Three cards, face down, squared up a little crooked: a pile.
    for (final (dx, dy, turn) in const [
      (0.16, 0.36, -0.12),
      (0.18, 0.30, 0.06),
      (0.2, 0.24, -0.02),
    ]) {
      canvas.save();
      canvas.translate(s * 0.5, s * 0.5);
      canvas.rotate(turn);
      canvas.translate(-s * 0.5, -s * 0.5);
      final card = RRect.fromRectAndRadius(
        Rect.fromLTWH(s * dx, s * dy - s * 0.12, s * 0.62, s * 0.62),
        Radius.circular(s * 0.06),
      );
      canvas.drawRRect(card, Paint()..color = const Color(0xFF0D47A1));
      canvas.drawRRect(
        card,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.05,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PilePainter old) => false;
}

/// The J♦ torn in two, its halves pulled [gap] apart and tilted [tilt]
/// radians away from each other: the partner cut off.
void paintSplitJack(
  Canvas canvas,
  Offset origin,
  double width, {
  required double gap,
  required double tilt,
}) {
  final h = width * 1.4;
  final card = RRect.fromRectAndRadius(
    origin & Size(width, h),
    Radius.circular(width * 0.1),
  );
  // A jagged tear down the middle.
  final tear = <Offset>[
    for (var i = 0; i <= 6; i++)
      Offset(
        origin.dx + width * (i.isEven ? 0.46 : 0.56),
        origin.dy + h * i / 6,
      ),
  ];
  Path half({required bool left}) {
    final path = Path()
      ..moveTo(left ? origin.dx - 1 : origin.dx + width + 1, origin.dy - 1);
    for (final p in tear) {
      path.lineTo(p.dx, p.dy);
    }
    return path
      ..lineTo(left ? origin.dx - 1 : origin.dx + width + 1, origin.dy + h + 1)
      ..close();
  }

  final text = TextPainter(
    text: TextSpan(
      text: 'J♦',
      style: TextStyle(
        color: const Color(0xFFC62828),
        fontSize: width * 0.5,
        fontWeight: FontWeight.w900,
        fontFamilyFallback: symbolFonts,
        height: 1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  for (final left in [true, false]) {
    canvas.save();
    final pivot = Offset(origin.dx + width / 2, origin.dy + h);
    canvas.translate(pivot.dx + (left ? -gap / 2 : gap / 2), pivot.dy);
    canvas.rotate(left ? -tilt : tilt);
    canvas.translate(-pivot.dx, -pivot.dy);
    canvas.clipPath(half(left: left));
    canvas.drawRRect(card, Paint()..color = Colors.white);
    canvas.drawRRect(
      card,
      Paint()
        ..color = Colors.black38
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 0.04,
    );
    text.paint(canvas, card.center - Offset(text.width / 2, text.height / 2));
    canvas.restore();
  }
}

/// A big, plain axe: a long wooden handle and a broad steel head with a
/// bright edge, for the moment a picker chops. [size] is its square box,
/// the handle's foot at the bottom middle.
void paintAxe(Canvas canvas, double size) {
  final s = size;
  // The handle.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.45, s * 0.12, s * 0.1, s * 0.86),
      Radius.circular(s * 0.05),
    ),
    Paint()..color = const Color(0xFF8D5524),
  );
  // The head: a broad blade to the left, with a curved cutting edge.
  final head = Path()
    ..moveTo(s * 0.56, s * 0.12)
    ..lineTo(s * 0.56, s * 0.34)
    ..lineTo(s * 0.34, s * 0.42)
    ..quadraticBezierTo(s * 0.06, s * 0.24, s * 0.16, s * 0.02)
    ..lineTo(s * 0.36, s * 0.1)
    ..close();
  canvas.drawPath(head, Paint()..color = const Color(0xFF90A4AE));
  canvas.drawPath(
    head,
    Paint()
      ..color = const Color(0xFF37474F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.025,
  );
  // The sharpened edge, bright.
  canvas.drawPath(
    Path()
      ..moveTo(s * 0.32, s * 0.4)
      ..quadraticBezierTo(s * 0.09, s * 0.24, s * 0.17, s * 0.05),
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.03,
  );
}

/// Who passed shows from the deal until the first card is played: a read
/// on the hands while picking, burying and stealing, and on the lead.
bool showsPasses(PhaseViewDto phase) => switch (phase) {
  PickPhaseViewDto() || BuryPhaseViewDto() || StealPhaseViewDto() => true,
  TrickPlayPhaseViewDto(:final trick, :final history) =>
    trick.isEmpty && history.isEmpty,
  _ => false,
};
