import 'package:flutter/material.dart';

import 'account_keeper.interface.dart';
import 'daily_match.dto.dart';
import 'clipboard.interface.dart';
import 'costly_moment_tile.dart';
import 'daily_match.interface.dart';
import 'result_bar.dart';
import 'share_text.interface.dart';

/// Today's match on the home screen: sign in to play, the next hand to
/// play, or the day's scores once every hand is played. Nothing when there
/// is no match today.
class DailyMatchCard extends StatefulWidget {
  const DailyMatchCard({
    super.key,
    required this.daily,
    required this.account,
    required this.onPlay,
    required this.onPractise,
    required this.onReview,
    required this.onRevisit,
    required this.onHistory,
    required this.share,
    required this.clipboard,
  });

  final IDailyMatch daily;
  final IAccountKeeper account;

  /// Opens the table for [ticket]'s hand; done once the player is back.
  final Future<void> Function(DailyTicketDto ticket) onPlay;

  /// Opens a finished [hand] again, offline with helps on.
  final Future<void> Function(DailyHandResultDto hand) onPractise;

  /// Opens hands where our AI came out behind, for the player to review.
  final Future<void> Function() onReview;

  /// Opens the hands the player has reviewed, to think again.
  final Future<void> Function() onRevisit;

  /// Opens the player's results over every day they finished.
  final Future<void> Function() onHistory;

  /// What a finished day says when shared, and where it is copied.
  final IShareText share;
  final IClipboard clipboard;

  @override
  State<DailyMatchCard> createState() => _DailyMatchCardState();
}

class _DailyMatchCardState extends State<DailyMatchCard> {
  DailyMatchDto? _match;
  DailyResultsDto? _results;
  var _busy = false;
  var _isPlaceShown = false;
  List<LeaderboardRowDto>? _board;

  @override
  void initState() {
    super.initState();
    widget.account.email.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.account.email.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final match = await widget.daily.today();
    final session = widget.account.session;
    final results = session == null
        ? null
        : await widget.daily.results(session);
    if (!mounted) return;
    setState(() {
      _match = match;
      _results = results;
    });
  }

  Future<void> _showOthers() async {
    setState(() => _isPlaceShown = true);
    final session = widget.account.session;
    if (session == null) return;
    final board = await widget.daily.leaderboard(session);
    if (mounted) setState(() => _board = board);
  }

  static String _signed(int n) => n > 0 ? '+$n' : (n < 0 ? '−${-n}' : '0');

  Widget _leaderboard(List<LeaderboardRowDto> rows, DailyResultsDto results) {
    final theme = Theme.of(context);
    Widget row(LeaderboardRowDto r) {
      final style = r.isMe
          ? TextStyle(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
            )
          : null;
      return Padding(
        key: r.isMe ? const Key('board-me') : null,
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            SizedBox(width: 32, child: Text('${r.place}.', style: style)),
            Expanded(
              child: Text(
                r.name,
                style: style,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            _Squares(widget.share.squares(r.hands, results.hands)),
            const SizedBox(width: 8),
            SizedBox(
              width: 40,
              child: Text(
                _signed(r.total),
                style: style,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final r in rows) row(r)],
    );
  }

  Future<void> _share(DailyMatchDto match, DailyResultsDto results) async {
    await widget.clipboard.copy(widget.share.forDay(match, results));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied. Paste it anywhere to share.')),
    );
  }

  Future<void> _play() async {
    final session = widget.account.session;
    if (session == null) return;
    setState(() => _busy = true);
    final ticket = await widget.daily.play(session);
    if (ticket != null) await widget.onPlay(ticket);
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  static String _ordinal(int n) {
    final suffix = (n % 100 >= 11 && n % 100 <= 13)
        ? 'th'
        : switch (n % 10) {
            1 => 'st',
            2 => 'nd',
            3 => 'rd',
            _ => 'th',
          };
    return '$n$suffix';
  }

  /// How a hand went beside the AI, said kindly.
  static String _verdict(DailyHandResultDto hand) {
    final ahead = hand.points - hand.ai;
    if (ahead > 0) return 'You beat the AI by $ahead!';
    if (ahead == 0) return 'You matched the AI';
    return '${-ahead} behind the AI';
  }

  static Widget _labelled(
    String label,
    Widget bar, {
    List<DailyMomentDto> moments = const [],
    VoidCallback? onPractise,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 4),
        bar,
        // One thing to try, the costliest: a list of mistakes discourages.
        for (final moment in moments.take(1)) CostlyMomentTile(moment),
        if (onPractise != null)
          TextButton.icon(
            icon: const Icon(Icons.replay, size: 18),
            label: const Text('Practise with helps'),
            onPressed: onPractise,
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final match = _match;
    if (match == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final results = _results;
    final Widget body;
    if (widget.account.session == null) {
      body = const Text('Sign in to play today\'s match.');
    } else if (results == null) {
      body = const SizedBox.shrink();
    } else {
      final hands = results.hands;
      final isDone = hands.length >= match.hands;
      int sum(num Function(DailyHandResultDto h) of) =>
          hands.fold(0, (a, h) => a + of(h).round());
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (results.streak > 0) Text('🔥 ${results.streak}-day streak'),
              const Spacer(),
              TextButton(
                key: const Key('daily-history'),
                onPressed: widget.onHistory,
                child: const Text('My results ›'),
              ),
            ],
          ),
          for (final (i, hand) in hands.indexed)
            _labelled(
              'Hand ${i + 1} · ${_verdict(hand)}',
              ResultBar(points: hand.points, ai: hand.ai, novice: hand.novice),
              moments: hand.moments,
              onPractise: () => widget.onPractise(hand),
            ),
          if (isDone) ...[
            const Divider(),
            _labelled(
              'Today',
              ResultBar(
                points: sum((h) => h.points),
                ai: sum((h) => h.ai),
                novice: hands.fold(0.0, (a, h) => a + h.novice),
              ),
            ),
            // The place only on asking: a rank can make play feel a test.
            if (results case DailyResultsDto(:final int place, :final int of))
              _isPlaceShown
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('${_ordinal(place)} of $of today'),
                          const SizedBox(height: 4),
                          if (_board case final rows?)
                            _leaderboard(rows, results),
                        ],
                      ),
                    )
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _showOthers,
                        child: const Text('See how others did'),
                      ),
                    ),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                key: const Key('share-daily'),
                icon: const Icon(Icons.share),
                label: const Text('Share'),
                onPressed: () => _share(match, results),
              ),
            ),
            const Divider(),
            const Text(
              'Help train our AI: review a few hands where it came out '
              'behind: make the call yourself, then tell us whose choice was '
              'better. Five hands at a time.',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  key: const Key('review-ai'),
                  icon: const Icon(Icons.psychology_alt_outlined),
                  label: const Text('Review hands'),
                  onPressed: widget.onReview,
                ),
                TextButton(
                  key: const Key('review-revisit'),
                  onPressed: widget.onRevisit,
                  child: const Text('Your answers'),
                ),
              ],
            ),
          ] else
            FilledButton.tonal(
              key: const Key('play-daily'),
              onPressed: _busy ? null : _play,
              child: Text('Play hand ${hands.length + 1} of ${match.hands}'),
            ),
        ],
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Today\'s match', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text(
              'Four hands, the same for everyone. Play them whenever you '
              'like today and see how you do beside the AI.',
            ),
            const SizedBox(height: 12),
            body,
          ],
        ),
      ),
    );
  }
}

/// A row's squares drawn as tiles: the browser may have no colour font for
/// 🟩🟨🟥, which then show as empty outlines. Anything else stays text.
class _Squares extends StatelessWidget {
  const _Squares(this.text);

  final String text;

  static const _colors = {
    '🟩': Color(0xFF4CAF50),
    '🟨': Color(0xFFFFC107),
    '🟥': Color(0xFFE53935),
  };

  @override
  Widget build(BuildContext context) {
    final marks = text.runes.map(String.fromCharCode).toList();
    if (marks.any((m) => m != '⭐' && !_colors.containsKey(m))) {
      return Text(text);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final m in marks)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: m == '⭐'
                ? const Icon(Icons.star, size: 18, color: Color(0xFFFFB300))
                : Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: _colors[m],
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
          ),
      ],
    );
  }
}
