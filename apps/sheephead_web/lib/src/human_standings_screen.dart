import 'package:flutter/material.dart';

import 'human_ranked.dto.dart';
import 'human_ranked.interface.dart';

/// Where the player stands among people in human ranked matches.
class HumanStandingsScreen extends StatefulWidget {
  const HumanStandingsScreen({
    super.key,
    required this.ranked,
    required this.session,
  });

  final IHumanRanked ranked;
  final String session;

  @override
  State<HumanStandingsScreen> createState() => _HumanStandingsScreenState();
}

class _HumanStandingsScreenState extends State<HumanStandingsScreen> {
  late final Future<List<HumanStandingRowDto>?> _rows = widget.ranked.standings(
    widget.session,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ranked vs people')),
    body: FutureBuilder(
      future: _rows,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snapshot.data;
        if (rows == null) {
          return const Center(child: Text('Couldn\'t load the standings.'));
        }
        if (rows.isEmpty) {
          return const Center(child: Text('Finish a match to be placed.'));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  '${row.place}. ${row.name} · ${row.rating.round()}'
                  '${row.isProvisional ? ' (provisional)' : ''} · '
                  '${row.matches} ${row.matches == 1 ? 'match' : 'matches'}',
                  style: row.isMe
                      ? const TextStyle(fontWeight: FontWeight.bold)
                      : null,
                ),
              ),
          ],
        );
      },
    ),
  );
}
