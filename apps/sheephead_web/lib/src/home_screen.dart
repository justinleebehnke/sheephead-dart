import 'package:flutter/material.dart';
import 'package:sheephead_engine/sheephead_engine.dart'
    show AiKind, AllPassRule, GameEndRule;

import 'game_factory.dart';
import 'lobby.interface.dart';
import 'server_about.dto.dart';
import 'table_controller.dart';
import 'table_screen.dart';
import 'version.dart';
import 'version_report.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.games});

  final GameFactory games;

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

  @override
  Widget build(BuildContext context) {
    final games = widget.games;
    return Scaffold(
      appBar: AppBar(title: const Text('Sheephead')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                '4-player Spitzer Sheephead',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Rounds: '),
                  DropdownButton<int>(
                    value: _rounds,
                    items: [
                      for (final n in [1, 2, 4, 8])
                        DropdownMenuItem(value: n, child: Text('$n')),
                    ],
                    onChanged: (n) => setState(() => _rounds = n!),
                  ),
                  const SizedBox(width: 24),
                  const Text('Computer: '),
                  DropdownButton<AiKind>(
                    key: const Key('opponents'),
                    value: _opponents,
                    items: const [
                      DropdownMenuItem(
                        value: AiKind.rules,
                        child: Text('Rules (explains)'),
                      ),
                      DropdownMenuItem(
                        value: AiKind.strongest,
                        child: Text('Strongest'),
                      ),
                    ],
                    onChanged: (k) => setState(() => _opponents = k!),
                  ),
                  const SizedBox(width: 24),
                  const Text('Seats: '),
                  DropdownButton<int>(
                    key: const Key('seats'),
                    value: _seats,
                    items: const [
                      DropdownMenuItem(value: 4, child: Text('4')),
                      DropdownMenuItem(
                        value: 5,
                        child: Text('5 (dealer sits)'),
                      ),
                    ],
                    onChanged: (n) => setState(() {
                      _seats = n!;
                      if (_aiSeats > _seats - 1) _aiSeats = _seats - 1;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'When everyone passes',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              RadioGroup<AllPassRule>(
                groupValue: _allPass,
                onChanged: (r) => setState(() => _allPass = r!),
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
                        'Play the hand: fewest points wins 1 from each player.',
                      ),
                      (
                        AllPassRule.redeal,
                        'Scrap and redeal',
                        'No doubles, and the scrapped hand does not count.',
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
                SwitchListTile(
                  contentPadding: const EdgeInsets.only(left: 24),
                  title: const Text('A player without a trick can win'),
                  value: _tricklessWin,
                  onChanged: (on) => setState(() => _tricklessWin = on),
                ),
              const SizedBox(height: 8),
              Text(
                'Rounds of doubles (4 hands)',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('When the cut card is the K♦'),
                value: _cutDoubles,
                onChanged: (on) => setState(() => _cutDoubles = on),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('When a hand ends 60/60'),
                value: _tiedHandDoubles,
                onChanged: (on) => setState(() => _tiedHandDoubles = on),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show partner odds'),
                subtitle: const Text(
                  'Each player shows how likely they are to be the picker\'s '
                  'partner, judged from the play. Tap one to see why.',
                ),
                value: _partnerOdds,
                onChanged: (on) => setState(() => _partnerOdds = on),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Play the last trick automatically'),
                subtitle: const Text(
                  'Everyone has one card left, so there is nothing to decide.',
                ),
                value: _autoLastTrick,
                onChanged: (on) => setState(() => _autoLastTrick = on),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Lay down automatically'),
                subtitle: const Text(
                  'Once a player is certain, from the cards they have seen, '
                  'to take every remaining trick, the rest of the hand plays '
                  'itself.',
                ),
                value: _autoLayDown,
                onChanged: (on) => setState(() => _autoLayDown = on),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Allow counting aids'),
                subtitle: const Text(
                  'Players may switch on a card tracker, a trump count and '
                  'points taken this hand.',
                ),
                value: _countingAids,
                onChanged: (on) => setState(() => _countingAids = on),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Face up, for teaching'),
                subtitle: const Text(
                  'Everyone sees every hand, the blind and the bury, so the '
                  'table can talk each choice through.',
                ),
                value: _faceUp,
                onChanged: (on) => setState(() => _faceUp = on),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Play out doubles at the end'),
                subtitle: const Text(
                  'Keep dealing after the last round until no doubles hands '
                  'remain; a passed-out last hand is redealt.',
                ),
                value: _playOutDoubles,
                onChanged: (on) => setState(() => _playOutDoubles = on),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                icon: const Icon(Icons.smart_toy_outlined),
                label: const Text('Play against the computer'),
                onPressed: _busy
                    ? null
                    : () => _open(
                        () async => games.offline(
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
                        ),
                      ),
              ),
              const Divider(height: 48),
              Text(
                'Play online',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Your name'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('Computer players: '),
                  DropdownButton<int>(
                    value: _aiSeats,
                    items: [
                      for (var n = 0; n < _seats; n++)
                        DropdownMenuItem(value: n, child: Text('$n')),
                    ],
                    onChanged: (n) => setState(() => _aiSeats = n!),
                  ),
                ],
              ),
              Row(
                children: [
                  const Text('Turn timer: '),
                  DropdownButton<int>(
                    key: const Key('turn-timer'),
                    value: _turnSeconds,
                    items: [
                      for (final s in const [0, 15, 30, 60])
                        DropdownMenuItem(
                          value: s,
                          child: Text(s == 0 ? 'Off' : '$s seconds'),
                        ),
                    ],
                    onChanged: (s) => setState(() => _turnSeconds = s!),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Allow observers'),
                subtitle: const Text(
                  'Others may watch with every card face up. The players '
                  'are told who is watching.',
                ),
                value: _allowObservers,
                onChanged: (on) => setState(() => _allowObservers = on),
              ),
              FilledButton.tonal(
                onPressed: _busy
                    ? null
                    : () => _open(() async {
                        final code = await games.lobby().openTable(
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
                          isFaceUp: _faceUp,
                          isCountingAidAllowed: _countingAids,
                          isObservingAllowed: _allowObservers,
                          turnSeconds: _turnSeconds,
                        );
                        return games.online(code, _name.text);
                      }),
                child: const Text('Open a new table'),
              ),
              const SizedBox(height: 16),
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
                        : () =>
                              _open(() => games.online(_code.text, _name.text)),
                    child: const Text('Join'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () =>
                              _open(() => games.watch(_code.text, _name.text)),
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
