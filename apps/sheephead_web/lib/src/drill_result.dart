import 'package:flutter/material.dart';

/// The end of a drill: the stars, mistakes and time, and what to do next.
class DrillResult extends StatelessWidget {
  const DrillResult({
    super.key,
    required this.stars,
    required this.mistakes,
    required this.elapsed,
    required this.limit,
    required this.onAgain,
    this.perfect = 'Perfect!',
  });

  final int stars;
  final int mistakes;
  final Duration elapsed;

  /// The time for 3 stars; null for a drill with no clock.
  final Duration? limit;
  final VoidCallback onAgain;

  /// The cheer for 3 stars.
  final String perfect;

  @override
  Widget build(BuildContext context) {
    final seconds = (elapsed.inMilliseconds / 1000).toStringAsFixed(1);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '★' * stars + '☆' * (3 - stars),
            style: const TextStyle(fontSize: 56, color: Colors.amber),
          ),
          const SizedBox(height: 12),
          Text(
            limit == null
                ? '$mistakes different from our AI'
                : '$mistakes mistakes · $seconds s',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(switch (stars) {
            3 => perfect,
            2 => switch (limit) {
              final limit? =>
                'No mistakes! Beat ${limit.inSeconds} s for 3 stars.',
              null => 'Close! Agree on every hand for 3 stars.',
            },
            _ => 'Get them all right to open the next lesson.',
          }, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          FilledButton(onPressed: onAgain, child: const Text('Try again')),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Back to the path'),
          ),
        ],
      ),
    );
  }
}
