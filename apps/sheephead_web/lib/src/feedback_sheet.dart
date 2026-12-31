import 'package:flutter/material.dart';

/// Asks for a report and sends it with [send], which gives the report's id,
/// or null when it could not be sent.
void showFeedbackSheet(
  BuildContext context, {
  required Future<String?> Function({
    required List<String> tags,
    required String comment,
  })
  send,
}) {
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
                  final id = await send(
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
