import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:sheephead_engine/sheephead_engine.dart'
    show AiKind, AllPassRule, GameEndRule;

import 'account_button.dart';
import 'name_dialog.dart';
import 'account_keeper.interface.dart';
import 'badge_strip.dart';
import 'daily_match_card.dart';
import 'game_factory.dart';
import 'lobby.interface.dart';
import 'server_about.dto.dart';
import 'settings_store.interface.dart';
import 'table_controller.dart';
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
  });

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

  /// Showing the table settings instead of the ways to play.
  bool _isEditing = false;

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

  @override
  Widget build(BuildContext context) {
    final games = widget.games;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Table settings' : 'Sheephead'),
        // Nothing on the left: the hosting badge sits there.
        automaticallyImplyLeading: false,
        actions: [
          if (_isEditing)
            TextButton.icon(
              key: const Key('settings-done'),
              icon: const Icon(Icons.check),
              label: const Text('Done'),
              onPressed: () => setState(() => _isEditing = false),
            ),
          if (!_isEditing && widget.account != null)
            AccountButton(widget.account!),
          if (!_isEditing)
            IconButton(
              key: const Key('settings'),
              tooltip: 'Table settings',
              icon: const Icon(Icons.settings),
              onPressed: () => setState(() => _isEditing = true),
            ),
        ],
      ),
      body: _isEditing
          ? _settingsView(context)
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    24,
                    24,
                    24,
                    24 + badgeStrip,
                  ),
                  children: [
                    Text(
                      '4-player Spitzer Sheephead',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    // The way in: one tap, with the settings kept from last time.
                    SizedBox(
                      height: 64,
                      child: FilledButton.icon(
                        icon: const Icon(Icons.smart_toy_outlined),
                        label: const Text(
                          'Play against the computer',
                          style: TextStyle(fontSize: 18),
                        ),
                        onPressed: _busy ? null : () => _open(_offline),
                      ),
                    ),
                    if (widget.learners case final learners?) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 56,
                        child: FilledButton.tonalIcon(
                          icon: const Icon(Icons.school_outlined),
                          label: const Text(
                            'Learn to play',
                            style: TextStyle(fontSize: 18),
                          ),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => games.training(
                                learners,
                                session: () => widget.account?.session,
                                signInNote: widget.account == null
                                    ? null
                                    : widget.signInNote,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    if (widget.account case final account?) ...[
                      DailyMatchCard(
                        daily: games.dailyMatch(),
                        account: account,
                        onPlay: (ticket) => _open(() => games.daily(ticket)),
                        onPractise: (hand) => _open(
                          () async =>
                              games.practice(seed: hand.seed, seat: hand.seat),
                        ),
                        onReview: () => _review(account),
                        onRevisit: () => _revisit(account),
                        share: games.shareText(),
                        clipboard: games.clipboard(),
                      ),
                      const SizedBox(height: 24),
                    ],
                    Text('Play online', style: theme.textTheme.titleMedium),
                    TextField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Your name'),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonal(
                      onPressed: _busy ? null : () => _open(_openOnline),
                      child: const Text('Open a new table'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _code,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: 'Table code',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.tonal(
                          onPressed: _busy
                              ? null
                              : () => _open(
                                  () => games.online(_code.text, _name.text),
                                ),
                          child: const Text('Join'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => _open(
                                  () => games.watch(_code.text, _name.text),
                                ),
                          child: const Text('Watch'),
                        ),
                      ],
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                    ],
                    const Divider(height: 48),
                    FutureBuilder<ServerAboutDto?>(
                      future: _about,
                      builder: (context, snapshot) {
                        final isDone =
                            snapshot.connectionState == ConnectionState.done;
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
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
