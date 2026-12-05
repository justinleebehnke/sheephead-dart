import 'package:flutter/material.dart';

import 'learner_book.interface.dart';

/// The lessons of the training path, in order (BACKLOG Epic C).
const trainingLessons = [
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
  (id: 'picking-advanced', title: 'Picking: close calls', isReady: true),
  (id: 'bury', title: 'Burying', isReady: false),
];

/// Lessons that never hold back the ones after them.
const optionalLessons = {'picking-advanced'};

/// "Who's learning?": pick or add a learner. No sign-in needed.
class TrainingScreen extends StatefulWidget {
  const TrainingScreen({
    super.key,
    required this.book,
    required this.openLesson,
  });

  final ILearnerBook book;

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
          for (final lesson in trainingLessons)
            _tile(learner, lesson.id, lesson.title, isReady: lesson.isReady),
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
