import 'dart:math';

import 'package:flutter/widgets.dart';

/// Shakes [child] from side to side, once, each time [count] goes up. It
/// moves only as drawn, so nothing around it shifts.
class Shake extends StatefulWidget {
  const Shake({super.key, required this.count, required this.child});
  final int count;
  final Widget child;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final _shaking = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );

  static const _reach = 7.0;
  static const _swings = 3;

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (widget.count > old.count) _shaking.forward(from: 0);
  }

  @override
  void dispose() {
    _shaking.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _shaking,
    child: widget.child,
    builder: (context, child) {
      final t = _shaking.value;
      // Dies away to nothing, so the card ends where it was.
      final dx = t == 1 ? 0.0 : sin(t * _swings * 2 * pi) * _reach * (1 - t);
      return Transform.translate(offset: Offset(dx, 0), child: child);
    },
  );
}
