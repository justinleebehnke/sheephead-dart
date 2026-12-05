import 'package:flutter/material.dart';

/// C.9: the payoff. The basics are done; play a first real game against
/// the computer.
class ReadyScreen extends StatelessWidget {
  const ReadyScreen({
    super.key,
    required this.onPlay,
    required this.onFinished,
  });

  /// Opens a first game against the computer.
  final Future<void> Function(BuildContext context) onPlay;
  final void Function(int stars) onFinished;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Ready to play')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('🎉', style: TextStyle(fontSize: 64)),
              const SizedBox(height: 16),
              Text(
                'You know the basics!',
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'Trump, strength, following suit, tricks, points, picking, '
                'burying and the partner card. Time for a real game against '
                'the computer: tap the lightbulb any time for a hint, with '
                'the reason behind it.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  onPressed: () {
                    onFinished(3);
                    onPlay(context);
                  },
                  child: const Text(
                    'Play my first game',
                    style: TextStyle(fontSize: 18),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'The lessons after this one are optional: come back any time '
                'to master the game.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
