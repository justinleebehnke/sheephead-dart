import 'package:flutter/material.dart';

import 'daily_match.dto.dart';
import 'daily_match.interface.dart';

/// Every daily match the player finished, against the AI: how far ahead
/// or behind it they are on average, and each day.
class DailyHistoryScreen extends StatefulWidget {
  const DailyHistoryScreen({
    super.key,
    required this.daily,
    required this.session,
  });

  final IDailyMatch daily;
  final String session;

  @override
  State<DailyHistoryScreen> createState() => _DailyHistoryScreenState();
}

enum _View { me, week, allTime }

class _DailyHistoryScreenState extends State<DailyHistoryScreen> {
  var _loading = true;
  DailyHistoryDto? _history;
  var _view = _View.me;
  List<StandingRowDto>? _rows;
  var _rowsLoading = false;

  Future<void> _show(_View view) async {
    setState(() {
      _view = view;
      _rows = null;
      _rowsLoading = view != _View.me;
    });
    if (view == _View.me) return;
    final rows = await widget.daily.standings(
      widget.session,
      allTime: view == _View.allTime,
    );
    if (!mounted || _view != view) return;
    setState(() {
      _rowsLoading = false;
      _rows = rows;
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final history = await widget.daily.history(widget.session);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _history = history;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My results')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SegmentedButton<_View>(
              segments: const [
                ButtonSegment(value: _View.me, label: Text('Me')),
                ButtonSegment(value: _View.week, label: Text('This week')),
                ButtonSegment(value: _View.allTime, label: Text('All time')),
              ],
              selected: {_view},
              showSelectedIcon: false,
              onSelectionChanged: (picked) => _show(picked.single),
            ),
          ),
          Expanded(
            child: _view == _View.me ? _mine(context) : _standings(context),
          ),
        ],
      ),
    );
  }

  Widget _standings(BuildContext context) {
    final rows = _rows;
    if (_rowsLoading) return const Center(child: CircularProgressIndicator());
    if (rows == null) {
      return const Center(child: Text('Couldn\'t load the standings.'));
    }
    if (rows.isEmpty) {
      return Center(
        child: Text(
          _view == _View.week
              ? 'Finish 3 days this week to be placed.'
              : 'Finish 5 days to be placed.',
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              '${row.place}. ${row.name} · ${_signed(row.avgVsAi, 1)} · '
              '${row.days} days',
              key: const Key('standing-row'),
              style: row.isMe
                  ? const TextStyle(fontWeight: FontWeight.bold)
                  : null,
            ),
          ),
      ],
    );
  }

  Widget _mine(BuildContext context) {
    final history = _history;
    return _loading
        ? const Center(child: CircularProgressIndicator())
        : history == null
        ? const Center(child: Text('Couldn\'t load your history.'))
        : history.days.isEmpty
        ? const Center(
            child: Text('Finish a daily match to start your history.'),
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_signed(history.avgVsAi, 1)} vs the AI',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                Text(
                  'Your points a day less what our AI scored with the '
                  'same cards.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Text(
                  '${history.daysPlayed} '
                  '${history.daysPlayed == 1 ? 'day' : 'days'} played',
                ),
                Text(
                  '🔥 ${history.streak}-day streak · '
                  'best ${history.bestStreak}',
                ),
                const SizedBox(height: 16),
                _Bars(history.days.reversed.toList()),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(
                    key: const Key('history-days'),
                    children: [
                      for (final day in history.days)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            '${_dateOf(day.date)} · ${_points(day.points)} '
                            '(AI ${_points(day.ai)}) · '
                            '${_signed(day.vsAi, 0)}',
                            key: const Key('history-day'),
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

/// [n] with its sign (+, a true minus, or ± for none) to [digits] places.
String _signed(num n, int digits) {
  final size = n.abs().toStringAsFixed(digits);
  if (n == 0) return '±$size';
  return n < 0 ? '−$size' : '+$size';
}

/// [n] as a plain score, with a true minus.
String _points(int n) => n < 0 ? '−${-n}' : '$n';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// A YYYY-MM-DD [date] as, e.g., "Sat, Dec 5".
String _dateOf(String date) {
  final d = DateTime.parse(date);
  return '${_weekdays[d.weekday - 1]}, ${_months[d.month - 1]} ${d.day}';
}

/// One bar a day, oldest on the left: up and green for a day ahead of the
/// AI, down and red for one behind, as tall as how far.
class _Bars extends StatelessWidget {
  const _Bars(this.days);
  final List<DailyHistoryDayDto> days;

  static const _half = 40.0;

  @override
  Widget build(BuildContext context) {
    final most = days.fold(1, (m, d) => d.vsAi.abs() > m ? d.vsAi.abs() : m);
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: _half * 2,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final day in days)
            Expanded(
              child: Tooltip(
                message: '${_dateOf(day.date)}: ${_signed(day.vsAi, 0)}',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Column(
                    key: const Key('history-bar'),
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: _bar(day.vsAi > 0, day, most, Colors.green),
                        ),
                      ),
                      Container(height: 1, color: scheme.outline),
                      Expanded(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: _bar(day.vsAi < 0, day, most, scheme.error),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bar(bool shown, DailyHistoryDayDto day, int most, Color color) =>
      FractionallySizedBox(
        heightFactor: shown ? day.vsAi.abs() / most : 0,
        child: Container(color: color),
      );
}
