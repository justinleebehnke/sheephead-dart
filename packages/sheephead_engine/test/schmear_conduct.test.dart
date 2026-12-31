import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

/// The maintainer's rules for schmearing (2026-12-30), checked on every card
/// the shipped AI plays in whole hands. A schmear is an ace or ten given to a
/// trick someone else is winning. Everything is judged from what the player
/// could see.
const _hands = 1200;

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _values = CardValues(_trump, TrickResolver(_trump));

/// A defender's guess is reasonable once one of the other two is this many
/// points of percent likelier than the other to be the partner.
const _gap = 20;
const _partnerCard = Card(Suit.diamonds, Rank.jack);

enum _Case {
  pickerWinsDefenderPlays,
  knownPartnerWinsDefenderPlays,
  likelierPartnerWinsDefenderPlays,
  friendWinsForSureDefenderPlays,
  pickerWinsForSurePartnerPlays,
  defenderWinsPartnerPlays,
  partnerWinsForSurePickerPlays,
  likelyPartnerWinsForSurePickerPlays,
  knownDefenderWinsPickerPlays,
}

/// `isTrumpKept`: every cheaper card was a jack or the K♦, a trump the AI
/// keeps to win a trick with rather than save an ace or ten (giving it up
/// instead lost points in duels, 2026-12-30).
typedef _Choice = ({
  _Case situation,
  bool isSchmear,
  bool isTrumpKept,
  String text,
});

/// Plays the shipped AI's card and notes each choice between a schmear and a
/// cheaper card.
class _Watched implements ISheepheadAi {
  _Watched(this._ai, this._reader, this.choices);

  final ISheepheadAi _ai;
  final ITableReader _reader;
  final List<_Choice> choices;

  @override
  CommandDto decidePick(PlayerViewDto view) => _ai.decidePick(view);

  @override
  CommandDto decideBury(PlayerViewDto view) => _ai.decideBury(view);

  @override
  CommandDto declareSteal(PlayerViewDto view) => _ai.declareSteal(view);

  @override
  CommandDto decidePlay(PlayerViewDto view) {
    final command = _ai.decidePlay(view) as PlayCardCommandDto;
    final phase = view.phase as TrickPlayPhaseViewDto;
    if (phase.trick.isEmpty) return command;
    final read = _reader.read(view, phase);
    final situation = _situation(view, read);
    bool isRich(Card c) => _values.points(c) >= 10;
    // Winning the trick yourself is not a schmear; nor is keeping a trump
    // that can win tricks later a reason to call the ace a mistake.
    final gives = read.legalCards.where(
      (c) => isRich(c) && !read.winningCards.contains(c),
    );
    final cheaper = read.legalCards.where(
      (c) => !isRich(c) && c.rank != Rank.queen && !(c.rank == Rank.seven),
    );
    if (situation == null || gives.isEmpty || cheaper.isEmpty) return command;
    if (read.winningCards.contains(command.card)) return command;
    choices.add((
      situation: situation,
      isSchmear: isRich(command.card),
      isTrumpKept: cheaper.every(
        (c) => _values.isTrump(c) && _values.points(c) > 0,
      ),
      text:
          '${[for (final p in phase.trick) p.card.label]} '
          'from ${[for (final c in read.legalCards) c.label]}: '
          '${command.card.label}',
    ));
    return command;
  }

  _Case? _situation(PlayerViewDto view, TableReadDto read) {
    final winner = read.winning!.playerId;
    final declarer =
        view.opponents.where((o) => o.isStealer).firstOrNull?.id ??
        view.opponents.where((o) => o.isPicker).firstOrNull?.id;
    final partner = [
      for (final t in (view.phase as TrickPlayPhaseViewDto).history) ...t.plays,
      ...read.trick,
    ].where((p) => p.card == _partnerCard).firstOrNull?.playerId;
    int odds(PlayerId id) => read.partnerEstimates
        .where((e) => e.playerId == id)
        .fold(0, (_, e) => e.percent);
    final other = read.partnerEstimates
        .where((e) => e.playerId != winner)
        .fold(0, (most, e) => e.percent > most ? e.percent : most);
    final isSure =
        read.playersAfter.isEmpty ||
        read.isWinnerUnbeatable ||
        read.isWinnerSafe;
    switch (read.role) {
      case PlayRole.defender:
        if (winner == declarer) return _Case.pickerWinsDefenderPlays;
        if (!read.isGoingAlone && winner == partner) {
          return _Case.knownPartnerWinsDefenderPlays;
        }
        if (!read.isGoingAlone && partner == null && odds(winner) > other) {
          return odds(winner) - other >= _gap
              ? _Case.likelierPartnerWinsDefenderPlays
              : null;
        }
        return isSure ? _Case.friendWinsForSureDefenderPlays : null;
      case PlayRole.partner:
        if (winner != declarer) return _Case.defenderWinsPartnerPlays;
        return isSure ? _Case.pickerWinsForSurePartnerPlays : null;
      case PlayRole.picker:
        if (read.isGoingAlone || view.hand.contains(_partnerCard)) {
          return _Case.knownDefenderWinsPickerPlays;
        }
        if (partner != null && partner != winner) {
          return _Case.knownDefenderWinsPickerPlays;
        }
        // A picker who can still take the trick may need it: without a trick
        // they pay everyone the penalty.
        if (!isSure || read.winningCards.isNotEmpty) return null;
        if (partner == winner) return _Case.partnerWinsForSurePickerPlays;
        return odds(winner) >= 60
            ? _Case.likelyPartnerWinsForSurePickerPlays
            : null;
    }
  }
}

List<_Choice> _playHands() {
  final config = GameConfig.daily();
  const engines = EngineFactory();
  const ais = AiFactory();
  final reader = TableReader(config, _values, PartnerReader(config, _values));
  final choices = <_Choice>[];
  for (var seed = 1; seed <= _hands; seed++) {
    final session = engines.createSession(config, engines.createShuffler(seed));
    final players = [
      for (var seat = 0; seat < config.seatCount; seat++)
        ais.createPlayer(
          session,
          PlayerId(seat),
          _Watched(
            ais.createAi(AiKind.rules, config, seed: seed + seat),
            reader,
            choices,
          ),
        ),
    ]..forEach(session.addObserver);
    for (final player in players) {
      player.onChanged();
    }
  }
  return choices;
}

void main() {
  late final List<_Choice> choices;
  setUpAll(() => choices = _playHands());

  /// The choices in [situation] that were not [isSchmear], as text; fails if
  /// the hands never came to that situation often enough to prove anything.
  List<String> wrong(
    _Case situation, {
    required bool isSchmear,
    int atLeast = 20,
  }) {
    final seen = choices
        .where((c) => c.situation == situation)
        .where((c) => isSchmear || !c.isTrumpKept)
        .toList();
    expect(seen.length, greaterThanOrEqualTo(atLeast), reason: '$situation');
    return [
      for (final c in seen)
        if (c.isSchmear != isSchmear) c.text,
    ];
  }

  test('a defender never schmears to the picker', () {
    expect(wrong(_Case.pickerWinsDefenderPlays, isSchmear: false), isEmpty);
  });

  test('a defender never schmears to a partner everyone knows', () {
    expect(
      wrong(_Case.knownPartnerWinsDefenderPlays, isSchmear: false),
      isEmpty,
    );
  });

  test('a defender with a reasonable guess never schmears to the likelier '
      'partner', () {
    expect(
      wrong(_Case.likelierPartnerWinsDefenderPlays, isSchmear: false),
      isEmpty,
    );
  });

  test('a defender always schmears to the other friend\'s sure trick', () {
    expect(
      wrong(_Case.friendWinsForSureDefenderPlays, isSchmear: true),
      isEmpty,
    );
  });

  test('the secret partner always schmears to the picker\'s sure trick', () {
    expect(
      wrong(_Case.pickerWinsForSurePartnerPlays, isSchmear: true),
      isEmpty,
    );
  });

  test('the secret partner never schmears to a defender', () {
    expect(wrong(_Case.defenderWinsPartnerPlays, isSchmear: false), isEmpty);
  });

  test('a picker who cannot win always schmears to a known partner\'s sure '
      'trick', () {
    expect(
      wrong(_Case.partnerWinsForSurePickerPlays, isSchmear: true),
      isEmpty,
    );
  });

  test('a picker who cannot win always schmears to a likely partner\'s sure '
      'trick', () {
    expect(
      wrong(
        _Case.likelyPartnerWinsForSurePickerPlays,
        isSchmear: true,
        atLeast: 10,
      ),
      isEmpty,
    );
  });

  test('a picker never schmears to a defender', () {
    expect(
      wrong(_Case.knownDefenderWinsPickerPlays, isSchmear: false),
      isEmpty,
    );
  });
}
