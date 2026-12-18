import 'package:flutter/material.dart';

import 'ranked_match.dto.dart';
import 'ranked_match.interface.dart';
import 'score_text.dart';

/// Where the player stands among ranked players, this week or all time.
class RankedStandingsScreen extends StatefulWidget {
  const RankedStandingsScreen({
    super.key,
    required this.ranked,
    required this.session,
  });

  final IRankedMatch ranked;
  final String session;

  @override
  State<RankedStandingsScreen> createState() => _RankedStandingsScreenState();
}

class _RankedStandingsScreenState extends State<RankedStandingsScreen> {
  List<RankedStandingRowDto>? _rows;
  var _allTime = false;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    _load(allTime: false);
  }

  Future<void> _load({required bool allTime}) async {
    setState(() {
      _allTime = allTime;
      _rows = null;
      _loading = true;
    });
    final rows = await widget.ranked.standings(
      widget.session,
      allTime: allTime,
    );
    if (!mounted || _allTime != allTime) return;
    setState(() {
      _rows = rows;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ranked standings')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('This week')),
                ButtonSegment(value: true, label: Text('All time')),
              ],
              selected: {_allTime},
              showSelectedIcon: false,
              onSelectionChanged: (picked) => _load(allTime: picked.single),
            ),
          ),
          Expanded(child: _standings()),
        ],
      ),
    );
  }

  Widget _standings() {
    final rows = _rows;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (rows == null) {
      return const Center(child: Text('Couldn\'t load the standings.'));
    }
    if (rows.isEmpty) {
      return Center(
        child: Text(
          _allTime
              ? 'Play 100 hands to be placed.'
              : 'Finish 20 hands this week to be placed.',
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final row in _rows ?? const <RankedStandingRowDto>[])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              '${row.place}. ${row.name} · '
              '${signedScore(row.perHand, 1)} a hand · ${row.hands} hands',
              key: const Key('ranked-standing-row'),
              style: row.isMe
                  ? const TextStyle(fontWeight: FontWeight.bold)
                  : null,
            ),
          ),
      ],
    );
  }
}
