import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_widget.dart';
import 'daily_match.dto.dart';

/// Something to try, from one costly choice: what the AI would have done
/// where the player chose otherwise, what its way would have scored, and
/// why it chose it.
class CostlyMomentTile extends StatelessWidget {
  const CostlyMomentTile(this.moment, {super.key});

  final DailyMomentDto moment;

  static String _card(Card c) => '${rankText(c.rank)}${suitText(c.suit)}';

  static String _did(CommandDto command) => switch (command) {
    PickCommandDto() => 'picked',
    PassCommandDto() => 'passed',
    StealCommandDto() => 'stole the blind',
    DeclineStealCommandDto() => 'let it be',
    PlayCardCommandDto(:final card) => 'played ${_card(card)}',
    BuryCommandDto(:final cards, :final chop) =>
      'buried ${cards.map<String>(_card).join(' ')}${chop ? ' and went alone' : ''}',
  };

  /// Where the choice was made: its trick, and the cards already on it.
  String _where() => switch ((moment.trick, moment.table)) {
    (0, _) => 'Something to try',
    (final trick, []) => 'Trick $trick, your lead',
    (final trick, final table) =>
      'Trick $trick, after ${table.map<String>(_card).join(' ')}',
  };

  static String _signed(int n) => n < 0 ? '−${-n}' : '$n';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.lightbulb_outline,
            size: 18,
            color: theme.colorScheme.tertiary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_where()}: you ${_did(moment.played)}, '
                  'the AI ${_did(moment.aiChoice)}.',
                ),
                Text(
                  'That one change would have scored ${_signed(moment.inHindsight)} '
                  'instead of ${_signed(moment.points)}.',
                  style: theme.textTheme.bodySmall,
                ),
                if (moment.reasons.isNotEmpty)
                  Text(
                    moment.reasons.join(' '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
