import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'scenario_review.dto.dart';
import 'scenario_review.interface.dart';
import 'table_controller.dart';
import 'table_screen.dart';

/// Opens one scenario's table: the hand played from its seat up to the
/// decision; [decided] is the reviewer's choice there.
typedef OpenReview =
    ({TableController controller, Future<CommandDto> decided}) Function(
      ScenarioTicketDto ticket,
    );

/// Reviewing our AI's decisions, one scenario after another: watch the
/// hand from the AI's seat, make the decision, see what the AI chose, say
/// whether it was a mistake or bad luck, then learn what it cost on that
/// deal. We never say who was right: we can't know.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({
    super.key,
    required this.review,
    required this.session,
    required this.open,
  });

  final IScenarioReview review;
  final String session;
  final OpenReview open;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  var _loading = true;
  ScenarioTicketDto? _ticket;
  TableController? _controller;
  CommandDto? _choice;
  String? _opinion;
  final _note = TextEditingController();
  var _sending = false;
  var _isIntroShown = false;
  ScenarioOutcomeDto? _outcome;
  String? _error;

  @override
  void initState() {
    super.initState();
    _next();
  }

  @override
  void dispose() {
    _controller?.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    _controller?.dispose();
    setState(() {
      _loading = true;
      _ticket = null;
      _controller = null;
      _choice = null;
      _opinion = null;
      _outcome = null;
      _error = null;
      _note.clear();
    });
    final ticket = await widget.review.next(widget.session);
    if (!mounted) return;
    if (ticket == null) {
      setState(() => _loading = false);
      return;
    }
    final table = widget.open(ticket);
    setState(() {
      _loading = false;
      _ticket = ticket;
      _controller = table.controller;
    });
    if (!_isIntroShown) {
      _isIntroShown = true;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Help train our AI'),
          content: const Text(
            'Our AI came out behind on these hands. Some were mistakes, some '
            'were just bad luck. You will watch each hand from the AI\'s '
            'seat, seeing everything it saw. When it is your turn, make the '
            'call; then tell us whether the AI was wrong or unlucky, and '
            'why.',
          ),
          actions: [
            FilledButton(
              key: const Key('review-start'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Start'),
            ),
          ],
        ),
      );
    }
    final choice = await table.decided;
    if (mounted && _ticket == ticket) setState(() => _choice = choice);
  }

  Future<void> _submit() async {
    final ticket = _ticket, choice = _choice, opinion = _opinion;
    if (ticket == null || choice == null || opinion == null) return;
    setState(() => _sending = true);
    final outcome = await widget.review.answer(
      widget.session,
      ticket,
      choice: choice,
      opinion: opinion,
      note: _note.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      _outcome = outcome;
      _error = outcome == null ? 'That didn\'t go through. Try again.' : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (controller == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Help train our AI')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'You have reviewed every hand we have for now. Thank you!',
              key: Key('review-none-left'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    return Stack(
      children: [
        TableScreen(controller: controller),
        Positioned(left: 0, right: 0, bottom: 0, child: _panel(context)),
      ],
    );
  }

  Widget _panel(BuildContext context) {
    final ticket = _ticket!;
    final choice = _choice;
    final outcome = _outcome;
    final Widget body;
    if (choice == null) {
      // Nothing over the table while the reviewer watches and decides.
      return const SizedBox.shrink();
    } else if (outcome == null) {
      body = _opinionForm(ticket, choice);
    } else {
      final impact = outcome.betterPoints - outcome.aiPoints;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'On this deal, that decision made a $impact-point difference: '
            'to ${_describe(outcome.better)} instead would have scored '
            '${_signed(outcome.betterPoints)}, not '
            '${_signed(outcome.aiPoints)}.',
            key: const Key('review-impact'),
          ),
          const SizedBox(height: 4),
          const Text(
            'Thank you. Whether that was knowable is what your answer tells '
            'us.',
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Done'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const Key('review-next'),
                onPressed: _next,
                child: const Text('Next hand'),
              ),
            ],
          ),
        ],
      );
    }
    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(padding: const EdgeInsets.all(16), child: body),
      ),
    );
  }

  Widget _opinionForm(ScenarioTicketDto ticket, CommandDto choice) {
    final isSame = _isSame(choice, ticket.aiChoice);
    final opinions = isSame
        ? const [('agree', 'Agree with the AI'), ('unsure', 'Not sure')]
        : const [
            ('luck', 'Just luck'),
            ('wrong', 'The AI was wrong'),
            ('unsure', 'Not sure'),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          isSame
              ? 'Our AI chose the same: to ${_describe(ticket.aiChoice)}.'
              : 'You chose to ${_describe(choice)}. Our AI chose to '
                    '${_describe(ticket.aiChoice)}.',
          key: const Key('review-ai-choice'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final (value, label) in opinions)
              ChoiceChip(
                key: Key('opinion-$value'),
                label: Text(label),
                selected: _opinion == value,
                onSelected: (_) => setState(() => _opinion = value),
              ),
          ],
        ),
        TextField(
          key: const Key('review-note'),
          controller: _note,
          maxLength: 280,
          decoration: const InputDecoration(
            labelText: 'Why? (optional)',
            counterText: '',
          ),
        ),
        if (_error case final error?)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            key: const Key('review-submit'),
            onPressed: _opinion == null || _sending ? null : _submit,
            child: const Text('Submit'),
          ),
        ),
      ],
    );
  }

  static String _signed(int points) => points > 0 ? '+$points' : '$points';

  static bool _isSame(CommandDto a, CommandDto b) => switch ((a, b)) {
    (PlayCardCommandDto(card: final x), PlayCardCommandDto(card: final y)) =>
      x == y,
    (
      BuryCommandDto(cards: final x, chop: final p),
      BuryCommandDto(cards: final y, chop: final q),
    ) =>
      p == q && x.toSet().containsAll(y) && y.toSet().containsAll(x),
    _ => a.runtimeType == b.runtimeType,
  };

  static String _describe(CommandDto command) => switch (command) {
    PickCommandDto() => 'pick',
    PassCommandDto() => 'pass',
    StealCommandDto() => 'steal the blind',
    DeclineStealCommandDto() => 'let the steal go',
    BuryCommandDto(:final cards, :final chop) =>
      'bury ${cards.map((c) => c.label).join(' and ')}'
          '${chop ? ' and go alone' : ''}',
    PlayCardCommandDto(:final card) => 'play the ${card.label}',
  };
}
