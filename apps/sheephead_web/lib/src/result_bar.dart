import 'package:flutter/material.dart';

/// Where a daily hand landed beside people-like players: one line from the
/// lowest score to the highest, with a marker for the novice, the AI and
/// the player, and each score written underneath. The hindsight-perfect
/// line is left out: no person can reach it, so it only discourages.
class ResultBar extends StatelessWidget {
  const ResultBar({
    super.key,
    required this.points,
    required this.ai,
    required this.novice,
  });

  final int points;
  final int ai;
  final double novice;

  static const _marker = 24.0;

  static String _signed(num n) {
    final text = n == n.roundToDouble()
        ? '${n.round().abs()}'
        : n.abs().toStringAsFixed(1);
    return n > 0 ? '+$text' : (n < 0 ? '−$text' : '0');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scores = [points, ai, novice];
    final low = scores.reduce((a, b) => a < b ? a : b).toDouble();
    final high = scores.reduce((a, b) => a > b ? a : b).toDouble();
    final span = high - low;
    double along(num score) => span == 0 ? 0.5 : (score - low) / span;

    Widget marker(String key, num score, Widget child) => Align(
      alignment: Alignment(along(score) * 2 - 1, 0),
      child: SizedBox(
        key: Key('bar-$key'),
        width: _marker,
        height: _marker,
        child: Center(child: child),
      ),
    );

    final muted = theme.colorScheme.outline;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: _marker,
          child: Stack(
            children: [
              Positioned(
                left: _marker / 2,
                right: _marker / 2,
                top: _marker / 2 - 1.5,
                height: 3,
                child: ColoredBox(
                  color: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
              marker(
                'novice',
                novice,
                Icon(Icons.school_outlined, size: 18, color: muted),
              ),
              marker(
                'ai',
                ai,
                Icon(Icons.smart_toy_outlined, size: 18, color: muted),
              ),
              marker(
                'you',
                points,
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: theme.colorScheme.onPrimary,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          children: [
            Text(
              'You ${_signed(points)}',
              style: TextStyle(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text('AI ${_signed(ai)}'),
            Text('Novice ${_signed(novice)}'),
          ],
        ),
      ],
    );
  }
}
