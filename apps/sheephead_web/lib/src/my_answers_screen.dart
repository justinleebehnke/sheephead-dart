import 'package:flutter/material.dart';

import 'review_screen.dart';
import 'scenario_review.dto.dart';
import 'scenario_review.interface.dart';

/// The hands a player has reviewed, newest first: tap one to watch it
/// again and give a fuller answer. The list is fetched again on return, so
/// a new answer shows.
class MyAnswersScreen extends StatefulWidget {
  const MyAnswersScreen({
    super.key,
    required this.review,
    required this.session,
    required this.revisit,
  });

  final IScenarioReview review;
  final String session;

  /// Opens [answered] to think again; done when the player comes back.
  final Future<void> Function(AnsweredScenarioDto answered) revisit;

  @override
  State<MyAnswersScreen> createState() => _MyAnswersScreenState();
}

class _MyAnswersScreenState extends State<MyAnswersScreen> {
  var _loading = true;
  List<AnsweredScenarioDto>? _answers;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final answers = await widget.review.mine(widget.session);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _answers = answers;
    });
  }

  Future<void> _open(AnsweredScenarioDto answered) async {
    await widget.revisit(answered);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final answers = _answers;
    return Scaffold(
      appBar: AppBar(title: const Text('Your answers')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : answers == null
          ? const _Message(
              'Your answers couldn\'t be fetched. Try again later.',
              key: Key('answers-error'),
            )
          : answers.isEmpty
          ? const _Message(
              'You haven\'t reviewed any hands yet.',
              key: Key('answers-none'),
            )
          : ListView(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    'Had second thoughts? Tap a hand to watch it again and '
                    'answer anew. Your first answer is kept too.',
                  ),
                ),
                for (final a in answers)
                  ListTile(
                    title: Text(
                      'You: ${describeChoice(a.choice)} · '
                      'AI: ${describeChoice(a.ticket.aiChoice)}',
                    ),
                    subtitle: Text(
                      [
                        opinionLabel(a.opinion),
                        if (a.note.isNotEmpty) '“${a.note}”',
                      ].join(' · '),
                    ),
                    trailing: const Icon(Icons.replay),
                    onTap: () => _open(a),
                  ),
              ],
            ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}
