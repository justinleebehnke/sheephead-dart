import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:sheephead_engine/sheephead_engine.dart'
    show AiKind, AllPassRule, GameEndRule;

import 'account_button.dart';
import 'name_dialog.dart';
import 'account_keeper.interface.dart';
import 'badge_strip.dart';
import 'daily_history_screen.dart';
import 'human_standings_screen.dart';
import 'ranked_match_screen.dart';
import 'tournament_screen.dart';
import 'daily_match_card.dart';
import 'game_factory.dart';
import 'lobby.interface.dart';
import 'server_about.dto.dart';
import 'settings_store.interface.dart';
import 'table_controller.dart';
import 'table_invite.dto.dart';
import 'my_answers_screen.dart';
import 'review_screen.dart';
import 'table_screen.dart';
import 'version.dart';
import 'version_report.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.games,
    this.settings,
    this.pace,
    this.learners,
    this.signInNote,
    this.account,
    this.signIn,
    this.inviteCode,
    this.humanRankedCode,
    this.tip,
  });

  /// Something worth knowing, shown under the first screen's buttons.
  final Widget? tip;

  /// The human ranked match a link names, if the page was opened from one:
  /// a signed-in player is seated there at once.
  final String? humanRankedCode;

  /// The table an invite link names, if the page was opened from one: the
  /// first screen is then that table's invite.
  final String? inviteCode;

  /// Who is signed in; no account icon when null.
  final IAccountKeeper? account;

  /// Following a sign-in link, if the page was opened from one: true once
  /// it signed the player in.
  final Future<bool>? signIn;

  final GameFactory games;

  /// Where the table settings are kept between visits, if anywhere.
  final ISettingsStore? settings;

  /// Where the player's own settings (pace, helps) are kept: the same ones
  /// each table reads and changes.
  final ISettingsStore? pace;

  /// Where training progress is kept; no Training button when null.
  final ISettingsStore? learners;

  /// Remembers whether the player skipped the note about signing in to
  /// keep training progress on every device.
  final ISettingsStore? signInNote;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _name = TextEditingController(text: 'Player');
  final _code = TextEditingController();
  int _rounds = 4;
  int _seats = 4;
  AiKind _opponents = AiKind.rules;
  int _aiSeats = 0;
  bool _allowObservers = false;
  int _turnSeconds = 0;
  bool _playOutDoubles = false;
  AllPassRule _allPass = AllPassRule.doubles;
  bool _tricklessWin = false;
  bool _cutDoubles = true;
  bool _tiedHandDoubles = true;
  bool _partnerOdds = true;
  bool _autoLastTrick = true;
  bool _autoLayDown = true;
  bool _faceUp = false;
  bool _countingAids = true;

  /// Which page of the home screen is showing.
  late _Page _page = widget.inviteCode == null ? _Page.home : _Page.invite;

  /// Who is at the invited table, looked up once.
  late final Future<TableInviteDto>? _invite = widget.inviteCode == null
      ? null
      : widget.games.lobby().invite(widget.inviteCode!);

  /// The player's own settings as saved, kept whole: only the pace is
  /// changed here, every help switched on at a table stays as it was.
  Map<String, Object?> _pace = {};

  double get _cardSeconds => (_pace['card'] as num?)?.toDouble() ?? 1.5;
  double? get _trickSeconds =>
      _pace.containsKey('trick') ? (_pace['trick'] as num?)?.toDouble() : 3;
  double get _eventSeconds => (_pace['event'] as num?)?.toDouble() ?? 3;

  void _setPace(String key, double? value) {
    _pace[key] = value;
    widget.pace?.save(jsonEncode(_pace));
  }

  @override
  void initState() {
    super.initState();
    widget.signIn?.then(_toldSignIn);
    if (widget.humanRankedCode != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _joinHumanRanked(widget.humanRankedCode!),
      );
    }
    try {
      final saved = widget.pace?.load();
      if (saved != null) _pace = jsonDecode(saved) as Map<String, Object?>;
    } on Object {
      _pace = {};
    }
    final saved = widget.settings?.load();
    if (saved == null) return;
    try {
      _restore(jsonDecode(saved) as Map<String, Object?>);
    } on Object {
      // Unreadable settings: start from the defaults.
    }
  }

  Map<String, Object?> get _saved => {
    'name': _name.text,
    'rounds': _rounds,
    'seats': _seats,
    'opponents': _opponents.name,
    'aiSeats': _aiSeats,
    'allowObservers': _allowObservers,
    'turnSeconds': _turnSeconds,
    'playOutDoubles': _playOutDoubles,
    'allPass': _allPass.name,
    'tricklessWin': _tricklessWin,
    'cutDoubles': _cutDoubles,
    'tiedHandDoubles': _tiedHandDoubles,
    'partnerOdds': _partnerOdds,
    'autoLastTrick': _autoLastTrick,
    'autoLayDown': _autoLayDown,
    'faceUp': _faceUp,
    'countingAids': _countingAids,
  };

  void _restore(Map<String, Object?> m) {
    T pick<T>(String key, T fallback) => m[key] is T ? m[key] as T : fallback;
    _name.text = pick('name', _name.text);
    _rounds = pick('rounds', _rounds);
    _seats = pick('seats', _seats);
    _opponents = AiKind.values.asNameMap()[m['opponents']] ?? _opponents;
    _aiSeats = pick('aiSeats', _aiSeats);
    _allowObservers = pick('allowObservers', _allowObservers);
    _turnSeconds = pick('turnSeconds', _turnSeconds);
    _playOutDoubles = pick('playOutDoubles', _playOutDoubles);
    _allPass = AllPassRule.values.asNameMap()[m['allPass']] ?? _allPass;
    _tricklessWin = pick('tricklessWin', _tricklessWin);
    _cutDoubles = pick('cutDoubles', _cutDoubles);
    _tiedHandDoubles = pick('tiedHandDoubles', _tiedHandDoubles);
    _partnerOdds = pick('partnerOdds', _partnerOdds);
    _autoLastTrick = pick('autoLastTrick', _autoLastTrick);
    _autoLayDown = pick('autoLayDown', _autoLayDown);
    _faceUp = pick('faceUp', _faceUp);
    _countingAids = pick('countingAids', _countingAids);
  }

  /// Changes settings, and keeps them for next time.
  void _set(VoidCallback change) {
    setState(change);
    widget.settings?.save(jsonEncode(_saved));
  }

  GameEndRule get _gameEnd =>
      _playOutDoubles ? GameEndRule.playOutDoubles : GameEndRule.endOnSchedule;
  bool _busy = false;
  late final Future<ServerAboutDto?> _about = widget.games.serverInfo().about();
  String? _error;

  Future<void> _open(Future<TableController> Function() make) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      widget.settings?.save(jsonEncode(_saved));
      final controller = await make();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TableScreen(controller: controller),
        ),
      );
      controller.dispose();
    } on LobbyException catch (e) {
      setState(() => _error = e.message);
    } on Object {
      setState(() => _error = 'Something went wrong connecting.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Hands where our AI came out behind, for a signed-in player to review.
  Future<void> _review(IAccountKeeper account) async {
    final session = account.session;
    if (session == null) return;
    final games = widget.games;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewScreen(
          review: games.scenarioReview(),
          session: session,
          open: games.review,
        ),
      ),
    );
  }

  /// A signed-in player's ranked match: each hand opens at its table.
  Future<void> _ranked(IAccountKeeper account) async {
    final session = account.session;
    if (session == null) return;
    final games = widget.games;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RankedMatchScreen(
          ranked: games.rankedMatch(),
          session: session,
          onPlay: (ticket) => _open(() => games.daily(ticket)),
        ),
      ),
    );
  }

  /// Opens a human ranked match of [seats] and sits down at its table,
  /// whose invite link the player shares.
  Future<void> _openHumanRanked(IAccountKeeper account, int seats) async {
    final session = account.session;
    if (session == null) return;
    final games = widget.games;
    await _open(() async {
      final ticket = await games.humanRanked().open(session, seats: seats);
      if (ticket == null) {
        throw const LobbyException('Could not open a ranked match.');
      }
      return games.humanRankedTable(ticket);
    });
  }

  /// Offers the player's unfinished match, if any, or a new one of 4 or 5.
  Future<void> _chooseHumanRanked(IAccountKeeper account) async {
    final session = account.session;
    final current = session == null
        ? null
        : await widget.games.humanRanked().current(session);
    if (!mounted) return;
    final seats = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Ranked vs people: 80 hands, no computer players'),
        children: [
          if (current != null)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(0),
              child: const Text('Continue my match'),
            ),
          for (final n in [4, 5])
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(n),
              child: Text('New match, $n players'),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(-1),
            child: const Text('Standings ›'),
          ),
        ],
      ),
    );
    if (seats == null || !mounted) return;
    if (seats == -1) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HumanStandingsScreen(
            ranked: widget.games.humanRanked(),
            session: session!,
          ),
        ),
      );
    } else if (seats == 0) {
      await _joinHumanRanked(current!);
    } else {
      await _openHumanRanked(account, seats);
    }
  }

  /// Opened from a match link, or continued: a signed-in player takes
  /// their seat at [code].
  Future<void> _joinHumanRanked(String code) async {
    final session = widget.account?.session;
    if (session == null) {
      setState(() => _error = 'Sign in to join this ranked match.');
      return;
    }
    final games = widget.games;
    await _open(() async {
      final ticket = await games.humanRanked().join(session, code);
      if (ticket == null) {
        throw const LobbyException('That ranked match is full or gone.');
      }
      return games.humanRankedTable(ticket);
    });
  }

  /// The current tournament: each hand opens at its table.
  Future<void> _tournament(IAccountKeeper account) async {
    final session = account.session;
    if (session == null) return;
    final games = widget.games;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TournamentScreen(
          tournament: games.tournament(),
          session: session,
          onPlay: (ticket) => _open(() => games.daily(ticket)),
        ),
      ),
    );
  }

  /// A signed-in player's results over every day they finished.
  Future<void> _history(IAccountKeeper account) async {
    final session = account.session;
    if (session == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DailyHistoryScreen(
          daily: widget.games.dailyMatch(),
          session: session,
        ),
      ),
    );
  }

  /// The hands a signed-in player has reviewed, to think again about.
  Future<void> _revisit(IAccountKeeper account) async {
    final session = account.session;
    if (session == null) return;
    final games = widget.games;
    final review = games.scenarioReview();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => MyAnswersScreen(
          review: review,
          session: session,
          revisit: (answered) => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ReviewScreen(
                review: review,
                session: session,
                open: games.review,
                revisit: answered,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The choices for a pace, with the saved value among them even if it is
  /// not one of the usual ones.
  static List<(T, String)> _pick<T>(T value, List<(T, String)> options) => [
    if (!options.any((o) => o.$1 == value)) (value, '$value s'),
    ...options,
  ];

  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 4),
    child: Text(title, style: Theme.of(context).textTheme.titleSmall),
  );

  Widget _switch(
    String title,
    String? detail,
    bool value,
    void Function(bool) onChanged,
  ) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: detail == null ? null : Text(detail),
    value: value,
    onChanged: (on) => _set(() => onChanged(on)),
  );

  Widget _dropdown<T>(
    String label,
    Key key,
    T value,
    List<(T, String)> options,
    void Function(T) onChanged,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        DropdownButton<T>(
          key: key,
          value: value,
          items: [
            for (final (v, text) in options)
              DropdownMenuItem(value: v, child: Text(text)),
          ],
          onChanged: (v) => _set(() => onChanged(v as T)),
        ),
      ],
    ),
  );

  Future<TableController> _offline() async => widget.games.offline(
    rounds: _rounds,
    gameEnd: _gameEnd,
    allPass: _allPass,
    isLeasterTricklessWinAllowed: _tricklessWin,
    isRoundOfDoublesCutEnabled: _cutDoubles,
    isTiedHandRoundOfDoubles: _tiedHandDoubles,
    isPartnerOddsShown: _partnerOdds,
    isLastTrickAutoPlayed: _autoLastTrick,
    isAutoLayDown: _autoLayDown,
    isFaceUp: _faceUp,
    isCountingAidAllowed: _countingAids,
    seatCount: _seats,
    opponentKind: _opponents,
  );

  Future<TableController> _openOnline() async {
    final code = await widget.games.lobby().openTable(
      rounds: _rounds,
      aiSeats: _aiSeats,
      seatCount: _seats,
      opponents: _opponents,
      gameEnd: _gameEnd,
      allPass: _allPass,
      isLeasterTricklessWinAllowed: _tricklessWin,
      isRoundOfDoublesCutEnabled: _cutDoubles,
      isTiedHandRoundOfDoubles: _tiedHandDoubles,
      isPartnerOddsShown: _partnerOdds,
      isLastTrickAutoPlayed: _autoLastTrick,
      isAutoLayDown: _autoLayDown,
      isObservingAllowed: _allowObservers,
      turnSeconds: _turnSeconds,
      isFaceUp: _faceUp,
      isCountingAidAllowed: _countingAids,
    );
    return widget.games.online(code, _name.text);
  }

  /// The table settings, kept on this device.
  Widget _settingsView(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24 + badgeStrip),
        children: [
          _section(context, 'Game'),
          _dropdown<int>('Rounds', const Key('rounds'), _rounds, [
            for (final n in const [1, 2, 4, 8, 12, 20]) (n, '$n'),
          ], (n) => _rounds = n),
          _dropdown<int>(
            'Seats',
            const Key('seats'),
            _seats,
            const [(4, '4'), (5, '5 (dealer sits)')],
            (n) {
              _seats = n;
              if (_aiSeats > _seats - 1) _aiSeats = _seats - 1;
            },
          ),
          _dropdown<AiKind>(
            'Computer',
            const Key('opponents'),
            _opponents,
            const [
              (AiKind.rules, 'Rules (explains)'),
              (AiKind.strongest, 'Strongest'),
            ],
            (k) => _opponents = k,
          ),
          _section(context, 'Pace'),
          _dropdown<double>(
            'Time to see each card played',
            const Key('pace-card'),
            _cardSeconds,
            _pick(_cardSeconds, const [
              (0, 'None'),
              (0.25, '¼ s'),
              (0.5, '½ s'),
              (1, '1 s'),
              (1.5, '1½ s'),
              (2, '2 s'),
              (3, '3 s'),
              (5, '5 s'),
            ]),
            (v) => _setPace('card', v),
          ),
          _dropdown<double?>(
            'Time to look at a finished trick',
            const Key('pace-trick'),
            _trickSeconds,
            _pick(_trickSeconds, const [
              (0.5, '½ s'),
              (1, '1 s'),
              (2, '2 s'),
              (3, '3 s'),
              (5, '5 s'),
              (8, '8 s'),
              (null, 'Until I tap'),
            ]),
            (v) => _setPace('trick', v),
          ),
          _dropdown<double>(
            'Time to watch a big moment',
            const Key('pace-event'),
            _eventSeconds,
            _pick(_eventSeconds, const [
              (1, '1 s'),
              (1.5, '1½ s'),
              (2, '2 s'),
              (3, '3 s'),
              (4, '4 s'),
              (5, '5 s'),
            ]),
            (v) => _setPace('event', v),
          ),
          _section(context, 'Scoring rules'),
          const Text('When everyone passes'),
          RadioGroup<AllPassRule>(
            groupValue: _allPass,
            onChanged: (r) => _set(() => _allPass = r!),
            child: Column(
              children: [
                for (final (rule, title, detail) in const [
                  (
                    AllPassRule.doubles,
                    'Redeal as doubles',
                    'Same dealer redeals; that hand pays ×2.',
                  ),
                  (
                    AllPassRule.leaster,
                    'Play a Leaster',
                    'Play the hand: fewest points wins 1 from each '
                        'player.',
                  ),
                  (
                    AllPassRule.redeal,
                    'Scrap and redeal',
                    'No doubles, and the scrapped hand does not '
                        'count.',
                  ),
                ])
                  RadioListTile<AllPassRule>(
                    contentPadding: EdgeInsets.zero,
                    title: Text(title),
                    subtitle: Text(detail),
                    value: rule,
                  ),
              ],
            ),
          ),
          if (_allPass == AllPassRule.leaster)
            _switch(
              'A player without a trick can win',
              null,
              _tricklessWin,
              (on) => _tricklessWin = on,
            ),
          _switch(
            'Round of doubles when the cut card is the K♦',
            null,
            _cutDoubles,
            (on) => _cutDoubles = on,
          ),
          _switch(
            'Round of doubles when a hand ends 60/60',
            null,
            _tiedHandDoubles,
            (on) => _tiedHandDoubles = on,
          ),
          _switch(
            'Play out doubles at the end',
            'Keep dealing after the last round until no doubles '
                'hands remain; a passed-out last hand is redealt.',
            _playOutDoubles,
            (on) => _playOutDoubles = on,
          ),
          _section(context, 'Play help'),
          _switch(
            'Play the last trick automatically',
            'Everyone has one card left, so there is nothing to '
                'decide.',
            _autoLastTrick,
            (on) => _autoLastTrick = on,
          ),
          _switch(
            'Lay down automatically',
            'Once a player is certain, from the cards they have '
                'seen, to take every remaining trick, the rest of '
                'the hand plays itself.',
            _autoLayDown,
            (on) => _autoLayDown = on,
          ),
          _switch(
            'Show partner odds',
            'Each player shows how likely they are to be the '
                'picker\'s partner, judged from the play. Tap one to '
                'see why.',
            _partnerOdds,
            (on) => _partnerOdds = on,
          ),
          _switch(
            'Allow counting aids',
            'Players may switch on a card tracker, a trump count '
                'and points taken this hand.',
            _countingAids,
            (on) => _countingAids = on,
          ),
          _switch(
            'Face up, for teaching',
            'Everyone sees every hand, the blind and the bury, so '
                'the table can talk each choice through.',
            _faceUp,
            (on) => _faceUp = on,
          ),
          _section(context, 'Online table'),
          _dropdown<int>('Computer players', const Key('ai-seats'), _aiSeats, [
            for (var n = 0; n < _seats; n++) (n, '$n'),
          ], (n) => _aiSeats = n),
          _dropdown<int>(
            'Turn timer',
            const Key('turn-timer'),
            _turnSeconds,
            const [
              (0, 'Off'),
              (15, '15 seconds'),
              (30, '30 seconds'),
              (60, '60 seconds'),
            ],
            (n) => _turnSeconds = n,
          ),
          _switch(
            'Allow observers',
            'Others may watch with every card face up. The players '
                'are told who is watching.',
            _allowObservers,
            (on) => _allowObservers = on,
          ),
          _section(context, 'About'),
          _versionText(),
        ],
      ),
    ),
  );

  void _toldSignIn(bool signedIn) {
    if (!mounted) return;
    final account = widget.account;
    final email = account?.email.value;
    if (signedIn && account != null && account.name.value == null) {
      showNameDialog(context, account, isFirst: true);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          signedIn
              ? 'Signed in as $email'
              : 'That sign-in link has expired or was used. Ask for a new one.',
        ),
      ),
    );
  }

  /// The app and server versions, for a bug report.
  Widget _versionText() => FutureBuilder<ServerAboutDto?>(
    future: _about,
    builder: (context, snapshot) {
      final isDone = snapshot.connectionState == ConnectionState.done;
      final report = versionReport(
        appVersion: webAppVersion,
        appBuild: webAppBuild,
        expectedServer: expectedServerVersion,
        server: snapshot.data,
      );
      final lines = isDone
          ? report.lines
          : [...report.lines.take(2), 'Server: checking…'];
      return Text(
        lines.join('\n'),
        style: TextStyle(
          fontSize: 12,
          color: isDone && report.isMismatch
              ? Colors.deepOrange
              : Colors.black54,
        ),
      );
    },
  );

  void _go(_Page page) => setState(() {
    _page = page;
    _error = null;
  });

  /// One full-width button of the first screen; all solid, so none looks
  /// switched off.
  Widget _bigButton(String label, IconData icon, VoidCallback? onPressed) =>
      SizedBox(
        height: 60,
        child: FilledButton.icon(
          icon: Icon(icon),
          label: Text(label, style: const TextStyle(fontSize: 18)),
          onPressed: onPressed,
        ),
      );

  Widget _pageOf(List<Widget> children) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24 + badgeStrip),
        children: children,
      ),
    ),
  );

  /// The first screen: the likeliest things a player came to do.
  Widget _homeView(BuildContext context) {
    final games = widget.games;
    final learners = widget.learners;
    final account = widget.account;
    return _pageOf([
      const SizedBox(height: 8),
      _bigButton(
        'Play now',
        Icons.play_arrow,
        _busy ? null : () => _open(_offline),
      ),
      const SizedBox(height: 12),
      _bigButton('Play with friends', Icons.group, () => _go(_Page.friends)),
      if (learners != null) ...[
        const SizedBox(height: 12),
        _bigButton(
          'Learn to play',
          Icons.school_outlined,
          () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => games.training(
                learners,
                session: () => account?.session,
                signInNote: account == null ? null : widget.signInNote,
              ),
            ),
          ),
        ),
      ],
      const SizedBox(height: 24),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: [
          if (account != null) ...[
            TextButton(
              onPressed: () => _go(_Page.daily),
              child: const Text("Today's match"),
            ),
            ValueListenableBuilder(
              valueListenable: account.email,
              builder: (_, email, _) => email == null
                  ? const SizedBox.shrink()
                  : Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(
                          onPressed: () => _ranked(account),
                          child: const Text('Ranked match'),
                        ),
                        TextButton(
                          onPressed: () => _tournament(account),
                          child: const Text('Tournament'),
                        ),
                        TextButton(
                          onPressed: () => _chooseHumanRanked(account),
                          child: const Text('Ranked vs people'),
                        ),
                      ],
                    ),
            ),
          ],
          TextButton(
            onPressed: () => _go(_Page.friends),
            child: const Text('Join with a code'),
          ),
        ],
      ),
      if (_error != null) ...[
        const SizedBox(height: 16),
        Text(_error!, style: const TextStyle(color: Colors.red)),
      ],
      ?widget.tip,
    ]);
  }

  /// Playing with people: open a table to share, or join one by its code.
  Widget _friendsView(BuildContext context) => _pageOf([
    TextField(
      controller: _name,
      decoration: const InputDecoration(labelText: 'Your name'),
    ),
    const SizedBox(height: 16),
    FilledButton(
      onPressed: _busy ? null : () => _open(_openOnline),
      child: const Text('Open a new table'),
    ),
    const SizedBox(height: 24),
    Row(
      children: [
        Expanded(
          child: TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Table code'),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: _busy
              ? null
              : () => _open(() => widget.games.online(_code.text, _name.text)),
          child: const Text('Join'),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () => _open(() => widget.games.watch(_code.text, _name.text)),
          child: const Text('Watch'),
        ),
      ],
    ),
    if (_error != null) ...[
      const SizedBox(height: 16),
      Text(_error!, style: const TextStyle(color: Colors.red)),
    ],
  ]);

  /// Arrived by an invite link: take a seat at that table, or watch.
  Widget _inviteView(BuildContext context) => FutureBuilder<TableInviteDto>(
    future: _invite,
    builder: (context, snapshot) {
      final theme = Theme.of(context);
      if (snapshot.hasError) {
        return _pageOf([
          Text(
            snapshot.error is LobbyException
                ? '${snapshot.error}'
                : 'Could not find that table.',
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => _go(_Page.home),
            child: const Text('Go to the home screen'),
          ),
        ]);
      }
      final invite = snapshot.data;
      if (invite == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final host = invite.host;
      return _pageOf([
        Text(
          host == null ? "You're invited to play" : '$host invited you to play',
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          'Table ${invite.code} · ${switch (invite.openSeats) {
            0 => 'no seats left',
            1 => '1 seat open',
            final n => '$n seats open',
          }}',
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Your name'),
        ),
        const SizedBox(height: 16),
        _bigButton(
          'Take a seat',
          Icons.event_seat,
          _busy
              ? null
              : () => _open(() => widget.games.online(invite.code, _name.text)),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy
              ? null
              : () => _open(() => widget.games.watch(invite.code, _name.text)),
          child: const Text('Just watch'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(_error!, style: const TextStyle(color: Colors.red)),
        ],
      ]);
    },
  );

  Widget _dailyView(IAccountKeeper account) {
    final games = widget.games;
    return _pageOf([
      DailyMatchCard(
        daily: games.dailyMatch(),
        account: account,
        onPlay: (ticket) => _open(() => games.daily(ticket)),
        onPractise: (hand) =>
            _open(() async => games.practice(seed: hand.seed, seat: hand.seat)),
        onReview: () => _review(account),
        onRevisit: () => _revisit(account),
        onHistory: () => _history(account),
        share: games.shareText(),
        clipboard: games.clipboard(),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final account = widget.account;
    final isHome = _page == _Page.home;
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (_page) {
          _Page.home => 'Sheephead',
          _Page.friends => 'Play with friends',
          _Page.daily => "Today's match",
          _Page.invite => 'Sheephead',
          _Page.settings => 'Table settings',
        }),
        // Nothing on the left at home: the hosting badge sits there.
        automaticallyImplyLeading: false,
        leading: isHome
            ? null
            : IconButton(
                key: const Key('home-back'),
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => _go(_Page.home),
              ),
        actions: [
          if (_page == _Page.settings)
            TextButton.icon(
              key: const Key('settings-done'),
              icon: const Icon(Icons.check),
              label: const Text('Done'),
              onPressed: () => _go(_Page.home),
            ),
          if (isHome && account != null) AccountButton(account),
          if (isHome)
            IconButton(
              key: const Key('settings'),
              tooltip: 'Table settings',
              icon: const Icon(Icons.settings),
              onPressed: () => _go(_Page.settings),
            ),
        ],
      ),
      body: switch (_page) {
        _Page.home => _homeView(context),
        _Page.friends => _friendsView(context),
        _Page.daily when account != null => _dailyView(account),
        _Page.daily => _homeView(context),
        _Page.settings => _settingsView(context),
        _Page.invite => _inviteView(context),
      },
    );
  }
}

enum _Page { home, friends, daily, settings, invite }
