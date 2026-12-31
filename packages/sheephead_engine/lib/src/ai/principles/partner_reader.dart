import '../../game_config.dart';
import '../../partner_estimate.dto.dart';
import '../../phase_view.dto.dart';
import '../../played_card.dto.dart';
import '../../player_id.dart';
import '../../player_view.dto.dart';
import '../../relative_seat.dart';
import 'card_values.interface.dart';
import 'partner_reader.interface.dart';

/// Reads the play for signs of the hidden partner, the way a player at the
/// table would: the partner leads trump and schmears the picker; a defender
/// beats the picker and feeds points against them. Uses only public play
/// and the viewer's own hand.
class PartnerReader implements IPartnerReader {
  const PartnerReader(
    this._config,
    this._values, {
    this.trumpLeadWeight = 7,
    this.schmearWeight = 2.2,
    this.beatPickerWeight = 2.5,
    this.feedDefenderWeight = 3,
    this.trumpInWeight = 1,
    this.failLeadWeight = 4,
    this.failLeadThroughWeight = 4,
    this.unshownWeight = 1.4,
    this.pickerHoldsPartnerCardWeight = 3.4,
  });

  /// The odds `AiKind.strongest`'s network was trained on, so it must keep
  /// seeing these. The rules AI also treats a player as the partner by them:
  /// they predict people worse than the defaults, but duel better there.
  const PartnerReader.forNetwork(this._config, this._values)
    : trumpLeadWeight = 20,
      schmearWeight = 1.2,
      beatPickerWeight = 5,
      feedDefenderWeight = 3,
      trumpInWeight = 1.5,
      failLeadWeight = 3,
      failLeadThroughWeight = 1,
      unshownWeight = 1,
      pickerHoldsPartnerCardWeight = 3.4;

  final GameConfig _config;
  final ICardValues _values;

  /// How many times likelier each sign makes (or, for a defender's sign,
  /// less likely) a player to be the partner. Taken from archived games by
  /// people, mostly one player's; they predict the AI and a careless beginner
  /// better than before, people not provably (see `AI_PRINCIPLES.md`).
  final double trumpLeadWeight;
  final double schmearWeight;
  final double beatPickerWeight;
  final double feedDefenderWeight;
  final double trumpInWeight;
  final double failLeadWeight;

  /// The same, when the picker plays last to the trick.
  final double failLeadThroughWeight;

  /// Less likely the partner, each time the J♦ could have been played and
  /// something else was that says nothing by itself.
  final double unshownWeight;

  /// How likely the picker is to be secretly holding the J♦ at the start of
  /// trick play, against [GameConfig.handSize] for each other player.
  /// Measured from simulated play: pickers hold it in about 22% of hands.
  final double pickerHoldsPartnerCardWeight;

  @override
  List<PartnerEstimateDto> estimate(PlayerViewDto view) {
    final phase = view.phase;
    if (phase is! TrickPlayPhaseViewDto || view.isLeaster) return const [];
    final me = view.id;
    final stealer = view.isIStealer
        ? me
        : view.opponents.where((o) => o.isStealer).firstOrNull?.id;
    final picker = view.isIPicker
        ? me
        : view.opponents.where((o) => o.isPicker).firstOrNull?.id;
    final isAlone =
        stealer != null ||
        view.isIGoingAlone ||
        view.opponents.any((o) => o.isPicker && o.isGoingAlone);
    if (picker == null || isAlone) return const [];

    final candidates = [
      for (final o in view.opponents)
        if (o.id != picker) o.id,
    ];
    if (view.hand.contains(_config.partnerCard)) {
      return [
        for (final id in candidates)
          PartnerEstimateDto(
            playerId: id,
            percent: 0,
            evidence: [
              picker == me
                  ? 'You hold the J♦, so you have no partner: you are '
                        'playing alone.'
                  : 'You hold the J♦, so you are the partner.',
            ],
          ),
      ];
    }

    final tricks = [
      for (final taken in phase.history) taken.plays,
      if (phase.trick.isNotEmpty) phase.trick,
    ];
    for (var t = 0; t < tricks.length; t++) {
      for (final play in tricks[t]) {
        if (play.card == _config.partnerCard) {
          return [
            for (final id in candidates)
              id == play.playerId
                  ? PartnerEstimateDto(
                      playerId: id,
                      percent: 100,
                      evidence: ['Played the J♦ in trick ${t + 1}.'],
                    )
                  : PartnerEstimateDto(
                      playerId: id,
                      percent: 0,
                      evidence: [
                        'Another player played the J♦ in trick ${t + 1}.',
                      ],
                    ),
          ];
        }
      }
    }

    final where = {
      for (final o in view.opponents)
        o.id: switch (o.seat) {
          RelativeSeat.left => 'on your left',
          RelativeSeat.across => 'across from you',
          RelativeSeat.right => 'on your right',
        },
    };
    final iAmPicker = picker == me;

    // Where the J♦ can be: in one of the unseen hands, or (when the viewer
    // isn't the picker) kept secretly by the picker. A buried J♦ must be
    // announced, so it isn't in the bury.
    final weights = {
      for (final id in candidates) id: _config.handSize.toDouble(),
    };
    var aloneWeight = iAmPicker ? 0.0 : pickerHoldsPartnerCardWeight;
    final evidence = {for (final id in candidates) id: <String>[]};
    // Playing order around the table, starting with the viewer.
    final seats = [
      me,
      for (final seat in RelativeSeat.values)
        for (final o in view.opponents)
          if (o.seat == seat) o.id,
    ];
    for (var t = 0; t < tricks.length; t++) {
      _readTrick(tricks[t], t + 1, picker, seats, weights, evidence);
    }

    // The J♦ is trump: whoever can't follow a trump lead can't hold it.
    final showedOut = <PlayerId, int>{};
    for (var t = 0; t < tricks.length; t++) {
      if (!_values.isTrump(tricks[t].first.card)) continue;
      for (final play in tricks[t].skip(1)) {
        if (!_values.isTrump(play.card)) {
          showedOut.putIfAbsent(play.playerId, () => t + 1);
        }
      }
    }
    for (final id in candidates) {
      final trick = showedOut[id];
      if (trick == null) continue;
      weights[id] = 0;
      evidence[id]!.add(
        'Didn\'t follow trump in trick $trick, so has no trump left and '
        'can\'t hold the J♦: not the partner.',
      );
    }
    final pickerShowedOut = showedOut[picker];
    if (pickerShowedOut != null) aloneWeight = 0;

    final total = weights.values.fold(0.0, (a, b) => a + b) + aloneWeight;
    final percents = {
      for (final id in candidates)
        id: total == 0 ? 0 : (100 * weights[id]! / total).round(),
    };
    var alonePercent = total == 0 ? 0 : (100 * aloneWeight / total).round();
    // Rounding: make the estimates add up to exactly 100.
    final drift =
        100 - alonePercent - percents.values.fold<int>(0, (a, b) => a + b);
    if (drift != 0 && total > 0) {
      final top = candidates.reduce(
        (a, b) => weights[b]! > weights[a]! ? b : a,
      );
      if (aloneWeight > weights[top]!) {
        alonePercent += drift;
      } else {
        percents[top] = percents[top]! + drift;
      }
    }

    final baseline = _config.handSize.toDouble();
    return [
      for (final id in candidates)
        PartnerEstimateDto(
          playerId: id,
          percent: percents[id]!,
          evidence: [
            if (evidence[id]!.isEmpty)
              'Nothing yet: this player has done nothing a partner or a '
                  'defender would give away.'
            else
              ...evidence[id]!,
            if (!showedOut.containsKey(id))
              for (final other in candidates)
                if (other != id && showedOut.containsKey(other))
                  'The player ${where[other]} can\'t hold the J♦, which '
                      'makes this player likelier.'
                else if (other != id && weights[other]! > baseline)
                  'The player ${where[other]} looks like the partner, which '
                      'makes this player less likely.',
            if (!iAmPicker && !showedOut.containsKey(id))
              if (pickerShowedOut != null)
                'The picker didn\'t follow trump in trick $pickerShowedOut, '
                    'so isn\'t secretly holding the J♦.'
              else if (alonePercent > 0)
                'The picker may be holding the J♦ and playing alone: about '
                    '$alonePercent% likely.',
          ],
        ),
    ];
  }

  void _readTrick(
    List<PlayedCardDto> trick,
    int number,
    PlayerId picker,
    List<PlayerId> seats,
    Map<PlayerId, double> weights,
    Map<PlayerId, List<String>> evidence,
  ) {
    final lead = trick.first;
    if (weights.containsKey(lead.playerId) && _values.isTrump(lead.card)) {
      weights[lead.playerId] = weights[lead.playerId]! * trumpLeadWeight;
      evidence[lead.playerId]!.add(
        'Led trump (the ${lead.card.label}) in trick $number: defenders '
        'rarely lead trump, the partner often does.',
      );
    } else if (weights.containsKey(lead.playerId) &&
        seats[(seats.indexOf(lead.playerId) + seats.length - 1) %
                seats.length] ==
            picker) {
      weights[lead.playerId] = weights[lead.playerId]! / failLeadThroughWeight;
      evidence[lead.playerId]!.add(
        'Led a fail suit (the ${lead.card.label}) in trick $number: the '
        'partner usually leads trump instead.',
      );
    } else if (weights.containsKey(lead.playerId)) {
      weights[lead.playerId] = weights[lead.playerId]! / failLeadWeight;
      evidence[lead.playerId]!.add(
        'Led a fail suit (the ${lead.card.label}) in trick $number: the '
        'partner usually leads trump instead.',
      );
    }
    var winning = lead;
    var pickerPlayed = lead.playerId == picker;
    for (final play in trick.skip(1)) {
      final id = play.playerId;
      final beats = _values.beats(play.card, winning.card, lead.card);
      final points = _values.points(play.card);
      if (weights.containsKey(id)) {
        final isTrumpLead = _values.isTrump(lead.card);
        var isTelling = false;
        if (!isTrumpLead &&
            _values.isTrump(play.card) &&
            winning.playerId != picker &&
            beats) {
          isTelling = trumpInWeight != 1;
          weights[id] = weights[id]! * trumpInWeight;
          if (isTelling) {
            evidence[id]!.add(
              'Trumped in (the ${play.card.label}) on a fail lead in trick '
              '$number, taking it from someone other than the picker.',
            );
          }
        }
        if (winning.playerId == picker && beats) {
          isTelling = true;
          weights[id] = weights[id]! / beatPickerWeight;
          evidence[id]!.add(
            "Beat the picker's ${winning.card.label} with the "
            '${play.card.label} in trick $number: acting like a defender.',
          );
        } else if (winning.playerId == picker && points >= 10) {
          isTelling = true;
          weights[id] = weights[id]! * schmearWeight;
          evidence[id]!.add(
            'Put $points points (the ${play.card.label}) on the picker\'s '
            'winning card in trick $number: helping the picker.',
          );
        } else if (pickerPlayed &&
            winning.playerId != picker &&
            !beats &&
            points >= 10) {
          isTelling = true;
          weights[id] = weights[id]! / feedDefenderWeight;
          evidence[id]!.add(
            'Put $points points (the ${play.card.label}) on a trick the '
            'picker was losing in trick $number: helping the defense.',
          );
        }
        final couldShow = isTrumpLead
            ? _values.isTrump(play.card)
            : _values.isTrump(play.card) || play.card.suit != lead.card.suit;
        if (couldShow && !isTelling) {
          weights[id] = weights[id]! / unshownWeight;
          if (unshownWeight != 1) {
            evidence[id]!.add(
              'Could have played the J♦ in trick $number and played the '
              '${play.card.label} instead: a small sign of a defender, as '
              'partners often show it early.',
            );
          }
        }
      }
      if (beats) winning = play;
      if (id == picker) pickerPlayed = true;
    }
  }
}
