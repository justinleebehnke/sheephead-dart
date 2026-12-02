import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:sheephead_engine/sheephead_engine.dart'
    show AiKind, AllPassRule, GameEndRule;

import 'game_factory.dart';
import 'lobby.interface.dart';
import 'server_about.dto.dart';
import 'settings_store.interface.dart';
import 'table_controller.dart';
import 'table_screen.dart';
import 'version.dart';
import 'version_report.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.games, this.settings});

  final GameFactory games;

  /// Where the table settings are kept between visits, if anywhere.
  final ISettingsStore? settings;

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

  @override
  void initState() {
    super.initState();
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

  /// Applies a preset: a starting point for the table settings, which can
  /// still be changed one by one.
  void _preset(_Preset preset) => _set(() {
    _allPass = AllPassRule.doubles;
    _cutDoubles = true;
    _tiedHandDoubles = true;
    _playOutDoubles = false;
    _tricklessWin = false;
    _autoLastTrick = true;
    _autoLayDown = true;
    _partnerOdds = true;
    _countingAids = true;
    _faceUp = preset == _Preset.teaching;
    _allowObservers = preset == _Preset.teaching;
    _opponents = AiKind.rules;
  });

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

  /// The table settings, kept on this device; the presets are starting
  /// points.
  Widget _settingsView(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final (preset, label) in const [
                (_Preset.standard, 'Standard'),
                (_Preset.beginner, 'Beginner'),
                (_Preset.teaching, 'Teaching'),
              ])
                ActionChip(
                  label: Text(label),
                  onPressed: () => _preset(preset),
                ),
            ],
          ),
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

  @override
  Widget build(BuildContext context) {
    final games = widget.games;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Table settings' : 'Sheephead'),
        leading: _isEditing
            ? IconButton(
                key: const Key('settings-done'),
                tooltip: 'Done',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _isEditing = false),
              )
            : null,
        actions: [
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
                  padding: const EdgeInsets.all(24),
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
                    const SizedBox(height: 24),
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

/// Starting points for the table settings.
enum _Preset { standard, beginner, teaching }
