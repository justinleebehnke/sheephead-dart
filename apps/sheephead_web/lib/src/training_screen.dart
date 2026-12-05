import 'package:flutter/material.dart';

import 'learner_book.interface.dart';
import 'settings_store.interface.dart';

/// The lessons of the training path, in order (BACKLOG Epic C): the core
/// path to a first game, then the mastery branches.
const trainingLessons = [
  (id: 'why-play', title: 'Why play Sheephead?', isReady: true),
  (id: 'trump-fail', title: 'Trump or fail', isReady: true),
  (id: 'strength-fail', title: 'Tens beat kings', isReady: true),
  (id: 'strength-diamonds', title: 'Low diamonds', isReady: true),
  (id: 'strength-jacks', title: 'Jacks', isReady: true),
  (id: 'strength-queens', title: 'Queens', isReady: true),
  (id: 'strength-seven', title: 'The 7 of diamonds', isReady: true),
  (id: 'strength-mixed', title: 'Trump beats fail', isReady: true),
  (id: 'strength-showdown', title: 'Trump showdown', isReady: true),
  (id: 'follow', title: 'Following suit', isReady: true),
  (id: 'trick', title: 'Who won the trick', isReady: true),
  (id: 'points', title: 'Points', isReady: true),
  (id: 'picking-basic', title: 'Picking: basic', isReady: true),
  (id: 'picking-intermediate', title: 'Picking: your seat', isReady: true),
  (id: 'bury-basic', title: 'Burying', isReady: true),
  (id: 'partner-rules', title: 'Partner and chopping', isReady: true),
  (id: 'ready', title: 'Ready to play', isReady: true),
  (id: 'picking-advanced', title: 'Picking: close calls', isReady: true),
  (id: 'count', title: 'The pick count', isReady: true),
  (id: 'bury-close', title: 'Burying: close calls', isReady: true),
  (id: 'chop', title: 'When to chop', isReady: true),
  (id: 'trick-points', title: 'Points in the trick', isReady: true),
  (id: 'trump-count', title: 'Counting trump', isReady: true),
  (id: 'partner-find', title: 'Finding the partner', isReady: true),
  (id: 'leading', title: 'Leading', isReady: true),
  (id: 'schmear', title: 'Schmearing', isReady: true),
  (id: 'steal', title: 'Stealing the blind', isReady: true),
  (id: 'doubles', title: 'Doubles', isReady: true),
  (id: 'leaster', title: 'Leaster', isReady: true),
  (
    id: 'scoring-defender',
    title: 'Scoring: what a defender pays',
    isReady: true,
  ),
  (id: 'scoring-2v2', title: 'Scoring: two against two', isReady: true),
  (id: 'scoring-alone', title: 'Scoring: going alone', isReady: true),
  (id: 'scoring-doubles', title: 'Scoring: doubles', isReady: true),
  (id: 'scoring-no-trick', title: 'Scoring: no trick', isReady: true),
];

/// The first lesson past the core path.
const firstMasteryLesson = 'picking-advanced';

/// Lessons that never hold back the ones after them: the opener and every
/// mastery lesson.
final optionalLessons = {
  'why-play',
  for (final l in trainingLessons.skipWhile((l) => l.id != firstMasteryLesson))
    l.id,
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
          for (final lesson in trainingLessons) ...[
            if (lesson.id == firstMasteryLesson)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 24, 8, 8),
                child: Text(
                  'Master the game (optional)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            _tile(learner, lesson.id, lesson.title, isReady: lesson.isReady),
          ],
        ],
      ),
    );
  }

  Widget _tile(
    String learner,
    String id,
    String title, {
    required bool isReady,
  }) {
    final isOpen = _book.isUnlocked(learner, id);
    final stars = _book.stars(learner, id);
    return Card(
      child: ListTile(
        leading: Icon(isOpen ? Icons.school : Icons.lock_outline),
        title: Text(title),
        subtitle: Text(
          '${optionalLessons.contains(id) ? 'Optional · ' : ''}'
          '${!isReady
              ? 'Coming soon'
              : isOpen
              ? '★' * stars + '☆' * (3 - stars)
              : 'Earn 2 stars on the lesson before'}',
        ),
        enabled: isOpen && isReady,
        onTap: () => _play(id),
      ),
    );
  }
}
