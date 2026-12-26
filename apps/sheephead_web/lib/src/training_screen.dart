import 'package:flutter/material.dart';

import 'learner_book.interface.dart';
import 'settings_store.interface.dart';

/// The lessons of the training path, in order (BACKLOG Epic C), in groups
/// that each teach one thing: the core path to a first game, then the
/// optional mastery groups.
const trainingGroups = [
  (
    title: 'Taking tricks',
    about: 'Which card beats which, and so who wins the points.',
    isOptional: false,
    lessons: [
      (id: 'trump-fail', title: 'Trump or fail'),
      (id: 'strength-fail', title: 'Tens beat kings'),
      (id: 'strength-diamonds', title: 'Low diamonds'),
      (id: 'strength-jacks', title: 'Jacks'),
      (id: 'strength-queens', title: 'Queens'),
      (id: 'strength-seven', title: 'The 7 of diamonds'),
      (id: 'strength-mixed', title: 'Trump beats fail'),
      (id: 'strength-showdown', title: 'Trump showdown'),
      (id: 'follow', title: 'Following suit'),
      (id: 'trick', title: 'Who won the trick'),
    ],
  ),
  (
    title: 'Your first hand',
    about:
        'What tricks are worth, when to pick, what to bury and who is with you.',
    isOptional: false,
    lessons: [
      (id: 'points', title: 'Points'),
      (id: 'pick-fast', title: 'When to pick'),
      (id: 'bury-basic', title: 'Burying'),
      (id: 'partner-rules', title: 'Partner or alone'),
      (id: 'ready', title: 'Ready to play'),
    ],
  ),
  (
    title: 'Advanced picking',
    about:
        'Count every card to find more hands worth picking, the way the hints do.',
    isOptional: true,
    lessons: [
      (id: 'card-values', title: 'The count: card by card'),
      (id: 'count', title: 'The count: the whole hand'),
      (id: 'pick-count', title: 'Pick or pass by the count'),
      (id: 'timid-table', title: 'Bold or timid table'),
    ],
  ),
  (
    title: 'Burying and going alone',
    about: 'Close calls for the picker, and when to steal.',
    isOptional: true,
    lessons: [
      (id: 'bury-close', title: 'Burying: close calls'),
      (id: 'chop', title: 'Chopping: close calls'),
      (id: 'steal', title: 'When to steal'),
    ],
  ),
  (
    title: 'Playing the cards',
    about: 'Leading, schmearing and reading what the others hold.',
    isOptional: true,
    lessons: [
      (id: 'leading', title: 'Leading'),
      (id: 'schmear', title: 'Schmearing'),
      (id: 'partner-find', title: 'Finding the partner'),
      (id: 'trump-count', title: 'Counting trump'),
      (id: 'trick-points', title: 'Points in the trick'),
    ],
  ),
  (
    title: 'Table rules and scores',
    about: 'Doubles, the Leaster and what each hand pays.',
    isOptional: true,
    lessons: [
      (id: 'doubles', title: 'Doubles'),
      (id: 'leaster', title: 'Leaster'),
      (id: 'scoring-defender', title: 'Scoring: what a defender pays'),
      (id: 'scoring-2v2', title: 'Scoring: two against two'),
      (id: 'scoring-alone', title: 'Scoring: going alone'),
      (id: 'scoring-doubles', title: 'Scoring: doubles'),
      (id: 'scoring-no-trick', title: 'Scoring: no trick'),
    ],
  ),
];

/// Every lesson, in path order.
final trainingLessons = [for (final g in trainingGroups) ...g.lessons];

/// Lessons that never hold back the ones after them: every mastery lesson.
final optionalLessons = {
  for (final g in trainingGroups)
    if (g.isOptional)
      for (final l in g.lessons) l.id,
};

/// "Who's learning?": pick or add a learner. No sign-in needed.
class TrainingScreen extends StatefulWidget {
  const TrainingScreen({
    super.key,
    required this.book,
    required this.openLesson,
    this.signInNote,
  });

  final ILearnerBook book;

  /// When given (signed out), remembers whether the player skipped the
  /// note about signing in to keep progress on every device; the note
  /// shows until they do.
  final ISettingsStore? signInNote;

  /// The screen for the lesson with [id]; it calls [onFinished] with the
  /// stars earned each time the drill is finished.
  final Widget Function(String id, void Function(int stars) onFinished)
  openLesson;

  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends State<TrainingScreen> {
  Future<void> _add() async {
    final field = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add a learner'),
        content: TextField(
          controller: field,
          autofocus: true,
          maxLength: 20,
          decoration: const InputDecoration(labelText: 'Name'),
          onSubmitted: (text) => Navigator.pop(context, text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, field.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    setState(() => widget.book.add(name.trim()));
  }

  Future<void> _open(String learner) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _PathScreen(learner: learner, parent: widget),
      ),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final learners = widget.book.learners;
    return Scaffold(
      appBar: AppBar(title: const Text("Who's learning?")),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (widget.signInNote case final note? when note.load() == null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_outlined),
                title: const Text('Keep progress on every device'),
                subtitle: const Text(
                  'Sign in from the home screen and each learner\'s stars '
                  'follow you. They are always kept on this device.',
                ),
                trailing: TextButton(
                  onPressed: () => setState(() => note.save('skipped')),
                  child: const Text('Skip'),
                ),
              ),
            ),
          for (final learner in learners)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SizedBox(
                height: 56,
                child: FilledButton.tonal(
                  onPressed: () => _open(learner),
                  child: Text(learner, style: const TextStyle(fontSize: 18)),
                ),
              ),
            ),
          OutlinedButton.icon(
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Add a learner'),
            onPressed: _add,
          ),
        ],
      ),
    );
  }
}

/// One learner's path: each lesson with its stars, locked until earned.
class _PathScreen extends StatefulWidget {
  const _PathScreen({required this.learner, required this.parent});

  final String learner;
  final TrainingScreen parent;

  @override
  State<_PathScreen> createState() => _PathScreenState();
}

class _PathScreenState extends State<_PathScreen> {
  ILearnerBook get _book => widget.parent.book;

  /// Two stars pass a lesson, as they unlock the next.
  bool _isDone(String id) => _book.stars(widget.learner, id) >= 2;

  Future<void> _play(String id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => widget.parent.openLesson(
          id,
          (stars) => _book.record(widget.learner, id, stars),
        ),
      ),
    );
    setState(() {});
  }

  Future<void> _confirm(String what, VoidCallback action) async {
    final isSure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$what ${widget.learner}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(what),
          ),
        ],
      ),
    );
    if (isSure == true) action();
  }

  @override
  Widget build(BuildContext context) {
    final learner = widget.learner;
    // The group being learned: the first with a lesson still to pass.
    final current = trainingGroups
        .where((g) => g.lessons.any((l) => !_isDone(l.id)))
        .firstOrNull;
    final firstOptional = trainingGroups.firstWhere((g) => g.isOptional);
    return Scaffold(
      appBar: AppBar(
        title: Text(learner),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.settings),
            onSelected: (choice) => switch (choice) {
              'unlock' => setState(
                () => _book.setUnlockAll(
                  learner,
                  isOn: !_book.isUnlockAll(learner),
                ),
              ),
              'reset' => _confirm(
                'Start over',
                () => setState(() => _book.reset(learner)),
              ),
              _ => _confirm('Remove', () {
                _book.remove(learner);
                Navigator.of(context).pop();
              }),
            },
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                value: 'unlock',
                checked: _book.isUnlockAll(learner),
                child: const Text('Unlock everything'),
              ),
              const PopupMenuItem(value: 'reset', child: Text('Start over')),
              const PopupMenuItem(value: 'remove', child: Text('Remove')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final group in trainingGroups) ...[
            if (group.isOptional && group == firstOptional)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 24, 8, 8),
                child: Text(
                  'Master the game (optional)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            Card(
              child: ExpansionTile(
                // A new key when the learner moves on opens the next group.
                key: ValueKey('${group.title}-${group == current}'),
                initiallyExpanded: group == current,
                shape: const Border(),
                title: Text(
                  group.title,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${group.about}\n'
                  '${group.lessons.where((l) => _isDone(l.id)).length} of '
                  '${group.lessons.length} done',
                ),
                children: [
                  for (final lesson in group.lessons)
                    _tile(learner, lesson.id, lesson.title),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _tile(String learner, String id, String title) {
    final isOpen = _book.isUnlocked(learner, id);
    final stars = _book.stars(learner, id);
    return ListTile(
      leading: Icon(isOpen ? Icons.school : Icons.lock_outline),
      title: Text(title),
      subtitle: Text(
        isOpen
            ? '★' * stars + '☆' * (3 - stars)
            : 'Earn 2 stars on the lesson before',
      ),
      enabled: isOpen,
      onTap: () => _play(id),
    );
  }
}
