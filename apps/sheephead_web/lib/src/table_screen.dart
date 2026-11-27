import 'package:flutter/material.dart' hide Card;
import 'package:flutter/services.dart';
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_widget.dart';

import 'table_controller.dart';

/// Marks trump on the cards in view (the house variant's trump order).
const _trump = TrumpEvaluator(TrumpOrders.spitzer);

class TableScreen extends StatelessWidget {
  const TableScreen({super.key, required this.controller});

  final TableController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final view = controller.view;
        return Scaffold(
          backgroundColor: const Color(0xFF1B5E20),
          appBar: AppBar(
            title: Text(
              controller.tableCode == null
                  ? 'Sheephead — vs computer'
                  : 'Table ${controller.tableCode}',
            ),
            actions: [
              if (controller.tableCode != null)
                IconButton(
                  tooltip: 'Copy table code',
                  icon: const Icon(Icons.copy),
                  onPressed: () => Clipboard.setData(
                    ClipboardData(text: controller.tableCode!),
                  ),
                ),
              IconButton(
                tooltip: 'Tricks taken this hand',
                icon: const Icon(Icons.history),
                onPressed: view.phase is TrickPlayPhaseViewDto
                    ? () => _showHistory(
                        context,
                        view,
                        (view.phase as TrickPlayPhaseViewDto).history,
                      )
                    : null,
              ),
              TextButton.icon(
                onPressed: controller.hint,
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('Hint'),
              ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  children: [
                    if (controller.connection != null)
                      _Banner(controller.connection!, Colors.orange),
                    if (controller.waiting case final waiting?)
                      _WaitingBanner(
                        text: waiting.text,
                        onSeatComputer: switch (waiting.openSeat) {
                          final int seat => () => controller.seatComputer(seat),
                          null => null,
                        },
                      ),
                    if (view.isLeaster)
                      const _Banner(
                        'Leaster: everyone passed. Fewest points wins.',
                        Colors.lightBlueAccent,
                      ),
                    if (view.isDoublesHand)
                      _Banner(_doublesText(view), Colors.amber),
                    Expanded(child: _TableArea(view: view)),
                    if (controller.message != null)
                      _Banner(controller.message!, Colors.white),
                    _ActionPanel(controller: controller),
                    _Hand(controller: controller),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

String _doublesText(PlayerViewDto view) {
  final count = view.queuedDoublesHands;
  return [
    if (view.isCutCardDoubles) 'Cut: K♦ — a round of doubles begins.',
    'Doubles hand — pays ×2',
    if (count > 0) '($count more to come)',
  ].join(' ');
}

/// Who the game is waiting for, with a way to put a computer player in a
/// seat the game is stuck on.
class _WaitingBanner extends StatelessWidget {
  const _WaitingBanner({required this.text, this.onSeatComputer});
  final String text;
  final VoidCallback? onSeatComputer;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(text, style: const TextStyle(color: Colors.black87)),
        if (onSeatComputer != null)
          TextButton.icon(
            onPressed: onSeatComputer,
            icon: const Icon(Icons.smart_toy_outlined),
            label: const Text('Seat a computer player'),
          ),
      ],
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(text, style: const TextStyle(color: Colors.black87)),
  );
}

String seatLabel(SeatedPlayer p) {
  final notes = [
    if (p.isDealer) 'dealer',
    if (p.isStealer)
      'stole the blind'
    else if (p.isRobbed)
      'picked (blind stolen)'
    else if (p.isPicker)
      p.isPartnerCardBuried
          ? 'picked (buried J♦)'
          : p.isGoingAlone
          ? 'picked (chop)'
          : 'picker'
    else if (p.isPartner)
      'partner'
    else if (p.isDeclinedSteal)
      'declined steal'
    else if (p.isPassed)
      'passed',
  ];
  return 'Player ${p.id.value}${notes.isEmpty ? '' : ' · ${notes.join(', ')}'}';
}

String selfLabel(PlayerViewDto v) {
  final notes = [
    if (v.isIDealer) 'you deal',
    if (v.isIStealer)
      'you stole the blind'
    else if (v.isIRobbed)
      'your blind was stolen'
    else if (v.isIPicker)
      v.isIGoingAlone ? 'you picked (alone)' : 'you picked'
    else if (v.isIPartner)
      'you are the partner (J♦)',
  ];
  return 'You${notes.isEmpty ? '' : ' · ${notes.join(', ')}'}';
}

class _TableArea extends StatelessWidget {
  const _TableArea({required this.view});
  final PlayerViewDto view;

  SeatedPlayer _at(RelativeSeat seat) =>
      view.opponents.firstWhere((o) => o.seat == seat);

  /// The card the viewer has on the table, if any.
  Card? _myCard() => switch (view.phase) {
    TrickPlayPhaseViewDto p =>
      p.trick.where((c) => c.playerId == view.id).firstOrNull?.card,
    TrickResultPhaseViewDto p => p.cardPlayed,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final phase = view.phase;
    if (phase is HandResultPhaseViewDto) return _Scores(view: view);
    if (phase is LeasterResultPhaseViewDto) return _Scores(view: view);
    if (phase is GameResultPhaseViewDto) return _Scores(view: view);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          _Seat(player: _at(RelativeSeat.across), view: view),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Long labels wrap rather than push off a phone screen.
                Flexible(
                  child: _Seat(player: _at(RelativeSeat.left), view: view),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: _Seat(player: _at(RelativeSeat.right), view: view),
                ),
              ],
            ),
          ),
          _PlayedSlot(card: _myCard()),
          const SizedBox(height: 6),
          Text(selfLabel(view), style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }
}

class _Seat extends StatelessWidget {
  const _Seat({required this.player, required this.view});
  final SeatedPlayer player;
  final PlayerViewDto view;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        seatLabel(player),
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white),
      ),
      const SizedBox(height: 6),
      _PlayedSlot(card: player.cardPlayed),
    ],
  );
}

/// Where a played card lands; cards fade and grow in as they are played.
class _PlayedSlot extends StatelessWidget {
  const _PlayedSlot({required this.card});
  final Card? card;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 64,
    width: 48,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: animation, child: child),
      ),
      child: card == null
          ? const SizedBox.shrink()
          : CardWidget(
              card!,
              key: ValueKey(card!.label),
              small: true,
              isTrump: _trump.isTrump(card!),
            ),
    ),
  );
}

void _showHistory(
  BuildContext context,
  PlayerViewDto view,
  List<TakenTrickDto> history,
) {
  String who(PlayerId id) => id == view.id ? 'You' : 'Player ${id.value}';
  showModalBottomSheet<void>(
    context: context,
    builder: (context) => SafeArea(
      child: history.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Text('No tricks taken yet this hand.'),
            )
          : ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(12),
              children: [
                for (final (i, trick) in history.indexed)
                  ListTile(
                    title: Text(
                      'Trick ${i + 1}: ${who(trick.winnerId)} took '
                      '${trick.points} points',
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 6,
                        children: [
                          for (final play in trick.plays)
                            Column(
                              children: [
                                CardWidget(
                                  play.card,
                                  small: true,
                                  isTrump: _trump.isTrump(play.card),
                                ),
                                Text(
                                  who(play.playerId),
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    ),
  );
}

class _Scores extends StatelessWidget {
  const _Scores({required this.view});
  final PlayerViewDto view;

  @override
  Widget build(BuildContext context) {
    final phase = view.phase;
    final scores = switch (phase) {
      HandResultPhaseViewDto p => p.results,
      LeasterResultPhaseViewDto p => p.results,
      GameResultPhaseViewDto p => p.standings,
      _ => const <PlayerScore>[],
    };
    final isGameOver = phase is GameResultPhaseViewDto;
    final top = scores.isEmpty
        ? 0
        : scores.map((s) => s.runningTotal).reduce((a, b) => a > b ? a : b);
    String name(PlayerScore s) => s.id == view.id
        ? selfLabel(view)
        : seatLabel(view.opponents.firstWhere((o) => o.id == s.id));
    String signed(int n) => n > 0 ? '+$n' : '$n';
    return Center(
      child: Container(
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isGameOver
                    ? 'Game over'
                    : phase is LeasterResultPhaseViewDto
                    ? 'Leaster result'
                    : 'Hand result',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (phase is LeasterResultPhaseViewDto) ...[
                const SizedBox(height: 4),
                Text(switch (phase.winnerId) {
                  null => 'Tied for fewest points: no payout.',
                  final w when w == view.id => 'You win the Leaster!',
                  final w => 'Player ${w.value} wins the Leaster.',
                }),
                const SizedBox(height: 8),
                const Text('The blind was:'),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final card in phase.blind)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: CardWidget(
                          card,
                          small: true,
                          isTrump: _trump.isTrump(card),
                        ),
                      ),
                  ],
                ),
              ],
              if (phase is HandResultPhaseViewDto) ...[
                const SizedBox(height: 4),
                Text(
                  'The picking side took ${phase.pickingSideCardPoints} '
                  'card points.',
                ),
                if (phase.isNoTrickPenalty)
                  const Text(
                    'The picker took no trick: they pay everyone the penalty.',
                  ),
                if (phase.isTiedHand)
                  const Text('60/60: a round of doubles follows.'),
              ],
              if (phase is GameResultPhaseViewDto && phase.endedOnPassedOutHand)
                const Text('The final hand was passed out.'),
              const SizedBox(height: 12),
              DataTable(
                columns: [
                  const DataColumn(label: Text('Player')),
                  if (!isGameOver)
                    const DataColumn(label: Text('Hand'), numeric: true),
                  const DataColumn(label: Text('Total'), numeric: true),
                ],
                rows: [
                  for (final s in scores)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            '${name(s)}'
                            '${isGameOver && s.runningTotal == top ? '  🏆' : ''}',
                          ),
                        ),
                        if (!isGameOver) DataCell(Text(signed(s.handPoints))),
                        DataCell(Text(signed(s.runningTotal))),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionPanel extends StatelessWidget {
  const _ActionPanel({required this.controller});
  final TableController controller;

  @override
  Widget build(BuildContext context) {
    final view = controller.view;
    final id = view.id;
    final myTurn = view.isMyTurnToAct;
    final (String prompt, List<Widget> buttons) = switch (view.phase) {
      PickPhaseViewDto() when myTurn => (
        'Would you like to pick?',
        [
          _button('Pick', () => controller.act(PickCommandDto(id))),
          _button('Pass', () => controller.act(PassCommandDto(id))),
        ],
      ),
      BuryPhaseViewDto p when myTurn => _bury(p),
      StealPhaseViewDto() when myTurn => (
        'Steal the blind? You would play alone against everyone, without '
            'seeing it.',
        [
          _button('Steal', () => controller.act(StealCommandDto(id))),
          _button('Decline', () => controller.act(DeclineStealCommandDto(id))),
        ],
      ),
      TrickPlayPhaseViewDto() when myTurn => (
        'Your turn: tap a card to play it.',
        <Widget>[],
      ),
      TrickResultPhaseViewDto p => (
        p.trickWinnerId == id
            ? 'You take the trick!'
            : 'Player ${p.trickWinnerId.value} takes the trick.',
        [_button('Continue', controller.proceed)],
      ),
      AllPassPhaseViewDto p => (
        p.isRedealDoubles
            ? 'Everyone passed — redealing as a doubles hand.'
            : 'Everyone passed — the hand is scrapped and redealt.',
        [_button('Continue', controller.proceed)],
      ),
      LeasterResultPhaseViewDto() => (
        '',
        [_button('Next hand', controller.proceed)],
      ),
      HandResultPhaseViewDto() => (
        '',
        [_button('Next hand', controller.proceed)],
      ),
      GameResultPhaseViewDto() => (
        'Thanks for playing!',
        [_button('Back to the lobby', () => Navigator.of(context).maybePop())],
      ),
      _ => ('Waiting for the other players…', <Widget>[]),
    };
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          if (prompt.isNotEmpty)
            Text(
              prompt,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: buttons),
        ],
      ),
    );
  }

  (String, List<Widget>) _bury(BuryPhaseViewDto phase) {
    final selected = controller.burySelection.toList();
    final ready = selected.length == 2;
    final needsAnnouncing = selected.any(phase.announcedBuryCards.contains);
    BuryCommandDto bury({required bool alone}) => BuryCommandDto(
      playerId: controller.view.id,
      cards: selected,
      chop: alone,
    );
    return (
      ready
          ? needsAnnouncing
                ? 'Burying the J♦ means going alone, announced to the table.'
                : 'Bury these two?'
          : 'Choose two cards to bury (${selected.length}/2).',
      [
        if (ready && needsAnnouncing)
          _button('Bury and announce', () => controller.act(bury(alone: true))),
        if (ready && !needsAnnouncing)
          _button('Bury', () => controller.act(bury(alone: false))),
        if (ready && !needsAnnouncing && phase.isChopAllowed)
          _button(
            'Bury and chop (go alone)',
            () => controller.act(bury(alone: true)),
          ),
      ],
    );
  }

  Widget _button(String label, VoidCallback onPressed) =>
      FilledButton(onPressed: onPressed, child: Text(label));
}

class _Hand extends StatelessWidget {
  const _Hand({required this.controller});
  final TableController controller;

  @override
  Widget build(BuildContext context) {
    final view = controller.view;
    final phase = view.phase;
    final myTurn = view.isMyTurnToAct;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Fit the whole hand on a phone screen: up to eight cards in a row.
        final count = view.hand.isEmpty ? 1 : view.hand.length;
        final width = ((constraints.maxWidth - 24) / count - 6).clamp(
          36.0,
          64.0,
        );
        Widget card(Card card) => switch (phase) {
          BuryPhaseViewDto() when myTurn => CardWidget(
            card,
            width: width,
            isTrump: _trump.isTrump(card),
            selected: controller.burySelection.contains(card),
            onTap: () => controller.toggleBury(card),
          ),
          TrickPlayPhaseViewDto p when myTurn => CardWidget(
            card,
            width: width,
            isTrump: _trump.isTrump(card),
            enabled: p.legalCards.contains(card),
            onTap: () => controller.act(
              PlayCardCommandDto(playerId: view.id, card: card),
            ),
          ),
          _ => CardWidget(card, width: width, isTrump: _trump.isTrump(card)),
        };
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final c in view.hand)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: card(c),
                ),
            ],
          ),
        );
      },
    );
  }
}
