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
    this.revisit,
  });

  final IScenarioReview review;
  final String session;
  final OpenReview open;

  /// A hand the player answered before, to watch again and answer anew;
  /// null to review new hands.
  final AnsweredScenarioDto? revisit;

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

  /// Hands answered on this visit; they come in batches of [_batch].
  var _answered = 0;
  static const _batch = 5;

  /// Which hand of the batch this is, from 1.
  int get _place => _answered % _batch + (_outcome == null ? 1 : 0);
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
    final revisit = widget.revisit;
    final ticket = revisit != null
        ? revisit.ticket
        : await widget.review.next(widget.session);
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
    if (!_isIntroShown && revisit == null) {
      _isIntroShown = true;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Help train our AI'),
          content: const Text(
            'Our AI came out behind on these hands. Some were mistakes, some '
            'were just bad luck. You will watch each hand from the AI\'s '
            'seat, seeing everything it saw. When it is your turn, make the '
            'call; then tell us whether its choice or yours is better, and '
            'why.\n\nFive hands at a time. Every answer is saved as you go, '
            'so stop whenever you like.',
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
    if (!mounted || _ticket != ticket) return;
    setState(() {
      _choice = choice;
      // Thinking again starts from what they said last time.
      if (revisit != null) {
        _note.text = revisit.note;
        final offered = _opinions(choice, ticket).map((o) => o.$1);
        if (offered.contains(revisit.opinion)) _opinion = revisit.opinion;
      }
    });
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
      if (outcome != null) _answered++;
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
        ListenableBuilder(
          listenable: controller,
          builder: (context, table) {
            final isWatching =
                _choice == null &&
                !(controller.isCaughtUp && controller.view.isMyTurnToAct);
            return Stack(
              children: [
                // Gray while the hand plays out: colour means it is the
                // reviewer's turn. Taps still reach the table, so a held
                // trick can be tapped on.
                ColorFiltered(
                  colorFilter: isWatching ? _gray : _clear,
                  child: table,
                ),
                if (isWatching)
                  Positioned(
                    top: kToolbarHeight + 8,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Material(
                        type: MaterialType.transparency,
                        child: Center(
                          child: Chip(
                            key: const Key('review-watching'),
                            avatar: const Icon(Icons.visibility_outlined),
                            label: Text(
                              widget.revisit != null
                                  ? 'Watching again: your turn is coming'
                                  : 'Hand $_place of $_batch · watching: '
                                        'your turn is coming',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
          // The keyboard covers the table while the note is typed; the table
          // keeps its size underneath rather than squashing to fit.
          child: MediaQuery.removeViewInsets(
            context: context,
            removeBottom: true,
            child: TableScreen(controller: controller),
          ),
        ),
        // Sits on top of the phone's keyboard while the note is typed.
        Positioned(
          left: 0,
          right: 0,
          bottom: MediaQuery.viewInsetsOf(context).bottom,
          child: _panel(context),
        ),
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
      final isBatchDone = _answered % _batch == 0;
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
          if (widget.revisit != null) ...[
            const Text(
              'Saved. Your first answer is kept too, so we can see how your '
              'thinking changed.',
              key: Key('review-saved'),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                key: const Key('review-back'),
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Back to my answers'),
              ),
            ),
          ] else ...[
            Text(
              isBatchDone
                  ? 'That is $_batch hands: thank you! Every answer is saved. '
                        'Stop here, or review $_batch more.'
                  : 'Saved. Hand ${_answered % _batch} of $_batch done.',
              key: const Key('review-saved'),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  key: const Key('review-done'),
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Done'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const Key('review-next'),
                  onPressed: _next,
                  child: Text(
                    isBatchDone ? 'Review $_batch more' : 'Next hand',
                  ),
                ),
              ],
            ),
          ],
        ],
      );
    }
    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        // Never taller than the space above the keyboard: scrolls instead.
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight:
                (MediaQuery.sizeOf(context).height -
                    MediaQuery.viewInsetsOf(context).bottom -
                    MediaQuery.paddingOf(context).top) *
                0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: body,
          ),
        ),
      ),
    );
  }

  Widget _opinionForm(ScenarioTicketDto ticket, CommandDto choice) {
    final isSame = _isSame(choice, ticket.aiChoice);
    final opinions = _opinions(choice, ticket);
    final revisit = widget.revisit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (revisit != null)
          Text(
            'Thinking again. Last time you chose to '
            '${_describe(revisit.choice)}: '
            '${opinionLabel(revisit.opinion)}.',
            key: const Key('review-place'),
          )
        else
          Text('Hand $_place of $_batch', key: const Key('review-place')),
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
          // Room to think out loud: grows from 3 lines to 8, then scrolls.
          minLines: 3,
          maxLines: 8,
          maxLength: 2000,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Why? (optional)',
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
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

  static const _gray = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 0.6, 0,
  ]);
  static const _clear = ColorFilter.mode(Colors.transparent, BlendMode.dst);

  /// The opinions offered for [choice]: whose is better when it differs
  /// from the AI's, or agreeing when it is the same.
  static List<(String, String)> _opinions(
    CommandDto choice,
    ScenarioTicketDto ticket,
  ) => [
    for (final value
        in _isSame(choice, ticket.aiChoice)
            ? const ['agree', 'unsure']
            : const ['ai', 'mine', 'unsure'])
      (value, opinionLabel(value)),
  ];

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

  static String _describe(CommandDto command) => describeChoice(command);
}

/// How an opinion reads to the player; the first wording's `luck` and
/// `wrong` too, for answers given before.
String opinionLabel(String opinion) => switch (opinion) {
  'ai' => 'The AI\'s choice is better',
  'mine' => 'My choice is better',
  'agree' => 'The right call',
  'luck' => 'The AI was unlucky',
  'wrong' => 'The AI made a mistake',
  _ => 'Can\'t tell',
};

/// A choice in words, to follow "to": "pick", "play the K♦".
String describeChoice(CommandDto command) => switch (command) {
  PickCommandDto() => 'pick',
  PassCommandDto() => 'pass',
  StealCommandDto() => 'steal the blind',
  DeclineStealCommandDto() => 'let the steal go',
  BuryCommandDto(:final cards, :final chop) =>
    'bury ${cards.map((c) => c.label).join(' and ')}'
        '${chop ? ' and go alone' : ''}',
  PlayCardCommandDto(:final card) => 'play the ${card.label}',
};
