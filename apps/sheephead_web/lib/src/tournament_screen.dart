import 'package:flutter/material.dart';

import 'daily_match.dto.dart';
import 'score_text.dart';
import 'tournament.dto.dart';
import 'tournament.interface.dart';

/// The current tournament: how far the player has got, their next hand,
/// and the standings.
class TournamentScreen extends StatefulWidget {
  const TournamentScreen({
    super.key,
    required this.tournament,
    required this.session,
    required this.onPlay,
  });

  final ITournament tournament;
  final String session;

  /// Opens the table for a hand; completes when the player leaves it.
  final Future<void> Function(DailyTicketDto ticket) onPlay;

  @override
  State<TournamentScreen> createState() => _TournamentScreenState();
}

class _TournamentScreenState extends State<TournamentScreen> {
  var _loading = true;
  var _busy = false;
  TournamentProgressDto? _progress;
  List<TournamentStandingRowDto> _rows = const [];

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final progress = await widget.tournament.progress(widget.session);
    final rows = await widget.tournament.standings(widget.session);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _progress = progress;
      _rows = rows ?? const [];
    });
  }

  Future<void> _play() async {
    setState(() => _busy = true);
    final ticket = await widget.tournament.play(widget.session);
    if (ticket != null) await widget.onPlay(ticket);
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    return Scaffold(
      appBar: AppBar(title: const Text('Tournament')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : progress == null
          ? const Center(child: Text('No tournament right now.'))
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    progress.name,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(
                    'Closes ${_dateOf(progress.endsAt)} · 20 rounds, the '
                    'same deals for everyone',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${progress.played} of ${progress.length} hands · '
                    '${plainScore(progress.points)} points',
                  ),
                  const SizedBox(height: 12),
                  if (progress.played >= progress.length)
                    const Text('You\'ve played every hand.')
                  else if (!progress.isOpen)
                    const Text('This tournament is over.')
                  else
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _busy ? null : _play,
                        child: Text(
                          'Play hand ${progress.played + 1} of '
                          '${progress.length}',
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final row in _rows)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              '${row.place}. ${row.name} · '
                              '${plainScore(row.points)} points'
                              '${row.played < progress.length ? ' · ${row.played} of ${progress.length} hands' : ''}',
                              key: const Key('tournament-row'),
                              style: row.isMe
                                  ? const TextStyle(fontWeight: FontWeight.bold)
                                  : null,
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

  /// "1 Feb" for an ISO-8601 UTC time.
  /// The day and time in the player's own time zone: "Sun, Jan 3 at 11:59 PM".
  String _dateOf(String iso) {
    final date = DateTime.parse(iso).toLocal();
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = '${date.minute}'.padLeft(2, '0');
    return '${_days[date.weekday - 1]}, ${_months[date.month - 1]} '
        '${date.day} at $hour:$minute ${date.hour < 12 ? 'AM' : 'PM'}';
  }
}
