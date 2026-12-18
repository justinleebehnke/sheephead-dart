import 'package:flutter/material.dart';

import 'daily_match.dto.dart';
import 'ranked_match.dto.dart';
import 'ranked_match.interface.dart';
import 'ranked_standings_screen.dart';
import 'score_text.dart';

/// The player's ranked match: how far ahead or behind the AI they are,
/// each hand so far, and the next hand to play.
class RankedMatchScreen extends StatefulWidget {
  const RankedMatchScreen({
    super.key,
    required this.ranked,
    required this.session,
    required this.onPlay,
  });

  final IRankedMatch ranked;
  final String session;

  /// Opens the table for [ticket]'s hand; done once the player is back.
  final Future<void> Function(DailyTicketDto ticket) onPlay;

  @override
  State<RankedMatchScreen> createState() => _RankedMatchScreenState();
}

class _RankedMatchScreenState extends State<RankedMatchScreen> {
  RankedMatchDto? _match;
  var _loading = true;
  var _busy = false;

  /// Sits the player at their next hand; once they are back, how it went.
  Future<void> _play() async {
    setState(() => _busy = true);
    final ticket = await widget.ranked.play(widget.session);
    if (ticket != null) await widget.onPlay(ticket);
    if (!mounted) return;
    setState(() => _busy = false);
    await _load();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final match = await widget.ranked.match(widget.session);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _match = match;
    });
  }

  @override
  Widget build(BuildContext context) {
    final match = _match;
    final isOver = match != null && match.hands.length >= match.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Ranked match')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : match == null
          ? const Center(child: Text('Couldn\'t load your match.'))
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${isOver ? 'Match over: ' : ''}'
                    '${signedScore(match.hands.fold(0, (a, h) => a + h.vsAi))} vs the AI',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (match.rating.hands > 0) Text(_ratingText(match.rating)),
                  Text(
                    'Your points less what our AI scored with the same '
                    'cards, from the same seat. Leave a hand and our AI '
                    'finishes it, less 3.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _play,
                      child: Text(
                        isOver
                            ? 'Start a new match'
                            : 'Play hand ${match.hands.length + 1} of '
                                  '${match.length}',
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('ranked-standings'),
                    onPressed: _standings,
                    child: const Text('Standings ›'),
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final (i, hand) in match.hands.indexed)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              'Hand ${i + 1} · ${plainScore(hand.points)} '
                              '(AI ${plainScore(hand.ai)}) · '
                              '${signedScore(hand.vsAi)}'
                              '${hand.hasLeft ? ' · left' : ''}',
                              key: const Key('ranked-hand'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  /// "Rating +0.4 a hand over 250 hands", or how far a provisional one has
  /// to go.
  String _ratingText(RankedRatingDto rating) =>
      'Rating ${signedScore(rating.perHand, 1)} a hand'
      '${rating.isProvisional ? ' · provisional, ${rating.hands} of 100 hands' : ' over ${rating.hands} hands'}';

  void _standings() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          RankedStandingsScreen(ranked: widget.ranked, session: widget.session),
    ),
  );
}
