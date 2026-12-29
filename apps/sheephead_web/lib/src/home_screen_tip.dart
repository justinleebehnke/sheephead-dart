import 'package:flutter/material.dart';

import 'phone.dart';
import 'settings_store.interface.dart';

/// Tells a phone player how to keep the game on their home screen, until
/// they say "Got it".
class HomeScreenTip extends StatefulWidget {
  const HomeScreenTip({
    super.key,
    required this.phone,
    required this.note,
    required this.learners,
  });

  final Phone phone;

  /// Remembers that the tip was put away.
  final ISettingsStore note;

  /// Training progress in this browser. An iPhone keeps a shortcut's apart,
  /// so a player who has some is told.
  final ISettingsStore learners;

  @override
  State<HomeScreenTip> createState() => _HomeScreenTipState();
}

class _HomeScreenTipState extends State<HomeScreenTip> {
  bool get _hasStars =>
      !const {null, '', '{}'}.contains(widget.learners.load());

  String get _how => switch (widget.phone) {
    Phone.iPhone =>
      'Tap Share in your browser (it may be behind the three dots), then '
          'Add to Home Screen.'
          '${_hasStars ? ' Your stars stay in this browser.' : ''}',
    Phone.android =>
      "Tap your browser's three-dot menu, then Add to Home screen.",
  };

  @override
  Widget build(BuildContext context) {
    if (widget.note.load() != null) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Keep Sheephead on your home screen',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(_how),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(() => widget.note.save('seen')),
                child: const Text('Got it'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
