import 'dart:math';

import 'package:flutter/material.dart'
    show MaterialPageRoute, Navigator, Widget;

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'clipboard.interface.dart';
import 'daily_match.dto.dart';
import 'daily_match.interface.dart';
import 'http_daily_match.dart';
import 'hand_reviews.interface.dart';
import 'http_hand_reviews.dart';
import 'http_human_ranked.dart';
import 'http_ranked_match.dart';
import 'human_ranked.interface.dart';
import 'http_tournament.dart';
import 'tournament.interface.dart';
import 'ranked_match.interface.dart';
import 'learner_book.dart';
import 'http_feedback_sender.dart';
import 'second_look.dart';
import 'second_look.interface.dart';
import 'http_lobby.dart';
import 'http_scenario_review.dart';
import 'http_server_info.dart';
import 'http_training_sync.dart';
import 'learner_merge.dart';
import 'synced_settings_store.dart';
import 'training_gate.dart';
import 'local_game_client.dart';
import 'local_hand_reviews.dart';
import 'lobby.interface.dart';
import 'review_game_client.dart';
import 'scenario_review.dto.dart';
import 'scenario_review.interface.dart';
import 'seat_store.interface.dart';
import 'server_info.interface.dart';
import 'settings_store.interface.dart';
import 'share_text.dart';
import 'share_text.interface.dart';
import 'system_clipboard.dart';
import 'table_controller.dart';
import 'choice_screen.dart';
import 'follow_screen.dart';
import 'points_screen.dart';
import 'strength_screen.dart';
import 'ready_screen.dart';
import 'table_screen.dart';
import 'training_screen.dart';
import 'trick_screen.dart';
import 'trump_fail_screen.dart';

/// Builds games for the app: offline against the AI, or online.
class GameFactory {
  const GameFactory(this.server, this._seats, [this._pace]);

  final Uri server;
  final ISeatStore _seats;

  /// Where each player's own settings (pace, helps) are kept between tables,
  /// if anywhere.
  final ISettingsStore? _pace;

  TableController offline({
    required int rounds,
    GameEndRule gameEnd = GameEndRule.endOnSchedule,
    AllPassRule allPass = AllPassRule.doubles,
    bool isLeasterTricklessWinAllowed = false,
    bool isRoundOfDoublesCutEnabled = true,
    bool isTiedHandRoundOfDoubles = true,
    bool isPartnerOddsShown = false,
    bool isLastTrickAutoPlayed = true,
    bool isAutoLayDown = true,
    bool isFaceUp = false,
    int seatCount = 4,
    AiKind opponentKind = AiKind.rules,
    bool isCountingAidAllowed = true,
  }) {
    final config = GameConfig.spitzer4(
      roundsPerGame: rounds,
      gameEnd: gameEnd,
      allPass: allPass,
      isLeasterTricklessWinAllowed: isLeasterTricklessWinAllowed,
      isRoundOfDoublesCutEnabled: isRoundOfDoublesCutEnabled,
      isTiedHandRoundOfDoubles: isTiedHandRoundOfDoubles,
      isPartnerOddsShown: isPartnerOddsShown,
      isLastTrickAutoPlayed: isLastTrickAutoPlayed,
      isAutoLayDown: isAutoLayDown,
      isFaceUp: isFaceUp,
      seatCount: seatCount,
      isCountingAidAllowed: isCountingAidAllowed,
    );
    const engines = EngineFactory();
    const ais = AiFactory();
    final seed = Random().nextInt(1 << 31);
    final session = RecordingSession(
      engines.createSession(config, engines.createShuffler(seed)),
    );
    final opponents = [
      for (var seat = 1; seat < seatCount; seat++)
        ais.createPlayer(
          session,
          PlayerId(seat),
          ais.createAi(opponentKind, config, seed: seed + seat),
        ),
    ];
    opponents.forEach(session.addObserver);
    final controller = TableController(
      LocalGameClient(
        session,
        const PlayerId(0),
        ais.createPlayer(
          session,
          const PlayerId(0),
          ais.createAi(AiKind.rules, config, seed: seed),
        ),
      ),
      ais.createAdvisor(config),
      pace: _pace,
      feedback: HttpFeedbackSender(server),
      secondLook: _secondLook(config),
      thinker: _thinker(config),
      handReviews: LocalHandReviews(
        session,
        const HandReviewerFactory(ais).create(config),
      ),
    );
    for (final opponent in opponents) {
      opponent.onChanged();
    }
    return controller;
  }

  /// A finished daily hand again, offline and with helps on: the same deal
  /// from the same seat, and the AI in the other seats seeded as the
  /// server seeds it (seed + seat), so it plays as it did.
  TableController practice({required int seed, required int seat}) {
    // The daily rules; the server only switches its helps off.
    final config = GameConfig.daily();
    const engines = EngineFactory();
    const ais = AiFactory();
    final session = RecordingSession(
      engines.createSession(config, engines.createShuffler(seed)),
    );
    final me = PlayerId(seat);
    final opponents = [
      for (var i = 0; i < config.seatCount; i++)
        if (i != seat)
          ais.createPlayer(
            session,
            PlayerId(i),
            ais.createAi(AiKind.rules, config, seed: seed + i),
          ),
    ];
    opponents.forEach(session.addObserver);
    final controller = TableController(
      LocalGameClient(
        session,
        me,
        ais.createPlayer(
          session,
          me,
          ais.createAi(AiKind.rules, config, seed: seed + seat),
        ),
      ),
      ais.createAdvisor(config),
      pace: _pace,
      feedback: HttpFeedbackSender(server),
      secondLook: _secondLook(config),
      thinker: _thinker(config),
      handReviews: LocalHandReviews(
        session,
        const HandReviewerFactory(ais).create(config),
      ),
    );
    for (final opponent in opponents) {
      opponent.onChanged();
    }
    return controller;
  }

  /// One of the AI's decisions to review, offline: the scenario's deal
  /// from its seat, the AI seeded as when the scenario was found
  /// (seed + seat) making the seat's choices until the decision, which is
  /// the reviewer's. [decided] is their choice there.
  ({TableController controller, Future<CommandDto> decided}) review(
    ScenarioTicketDto ticket,
  ) {
    final config = GameConfig.daily();
    const engines = EngineFactory();
    const ais = AiFactory();
    final seed = ticket.seed;
    final session = engines.createSession(config, engines.createShuffler(seed));
    final others = [
      for (var i = 0; i < config.seatCount; i++)
        if (i != ticket.seat)
          ais.createPlayer(
            session,
            PlayerId(i),
            ais.createAi(AiKind.rules, config, seed: seed + i),
          ),
    ];
    others.forEach(session.addObserver);
    final client = ReviewGameClient(
      session,
      PlayerId(ticket.seat),
      ais.createAi(AiKind.rules, config, seed: seed + ticket.seat),
      ticket.decision,
    );
    final controller = TableController(
      client,
      ais.createAdvisor(config),
      pace: _pace,
      feedback: HttpFeedbackSender(server),
      isReview: true,
    );
    for (final other in others) {
      other.onChanged();
    }
    client.onChanged();
    return (controller: controller, decided: client.decided);
  }

  static IThinker _thinker(GameConfig config) => const ThinkerFactory(
    AiFactory(),
  ).create(config, seed: Random().nextInt(1 << 31));

  static ISecondLook _secondLook(GameConfig config) {
    const ais = AiFactory();
    return SecondLook(ais.createAdvisor(config), ais.createEqualCards(config));
  }

  IScenarioReview scenarioReview() => HttpScenarioReview(server);

  IServerInfo serverInfo() => HttpServerInfo(server);

  ILobby lobby() => HttpLobby(server, const ProtocolCodec(), _seats);

  /// Watches [code] as an observer: every card face up, nothing to play.
  Future<TableController> watch(String code, String name) async {
    final client = await lobby().watch(code, name);
    return TableController(
      client,
      const AiFactory().createAdvisor(GameConfig.spitzer4()),
      tableCode: code.trim().toUpperCase(),
      isObserving: true,
      pace: _pace,
      feedback: HttpFeedbackSender(server),
    );
  }

  Future<TableController> online(String code, String name) async {
    final client = await lobby().sitDown(code, name);
    return TableController(
      client,
      const AiFactory().createAdvisor(GameConfig.spitzer4()),
      tableCode: code.trim().toUpperCase(),
      pace: _pace,
      feedback: HttpFeedbackSender(server),
      secondLook: _secondLook(GameConfig.spitzer4()),
      thinker: _thinker(GameConfig.spitzer4()),
      handReviews: _handReviews(code.trim().toUpperCase()),
    );
  }

  /// The finished hands at a table this device has a seat at.
  IHandReviews? _handReviews(String code) => switch (_seats.tokenFor(code)) {
    final token? => HttpHandReviews(
      server,
      const HandReviewCodec(ProtocolCodec()),
      code,
      token,
    ),
    null => null,
  };

  IDailyMatch dailyMatch() => HttpDailyMatch(server);

  IRankedMatch rankedMatch() => HttpRankedMatch(server);

  IHumanRanked humanRanked() => HttpHumanRanked(server);

  /// The server's tournaments.
  ITournament tournament() => HttpTournament(server);

  /// The multiple-choice lessons: which drill, the tip shown above it, the
  /// seconds for 3 stars, and whether the answer is the AI's judgement.
  static const _choiceLessons = {
    'pick-fast': (
      lesson: ChoiceLesson.pickFast,
      tip:
          'First or second: pick with 4 trumps. Third or dealer: 3.\n'
          'Don\'t count the J♦. Holding it: 5 others, or 3 as the dealer.',
      seconds: 60,
      isJudgement: false,
    ),
    'card-values': (
      lesson: ChoiceLesson.cardValues,
      tip:
          'Each trump 5 · Q♣ +4 · 7♦ Q♠ +2 · red queens, fail aces and tens '
          '+1 · K♦ 9♦ 8♦ −1. Leave out the J♦.',
      seconds: 90,
      isJudgement: false,
    ),
    'pick-count': (
      lesson: ChoiceLesson.pickCount,
      tip:
          'Pick at 20 first or second, 14 third or dealer. Holding the J♦: '
          '23, 24, 23 and 15.',
      seconds: 150,
      isJudgement: false,
    ),
    'bury-basic': (
      lesson: ChoiceLesson.buryBasic,
      tip:
          'The bury counts for you. Keep your trump; bury points; '
          'empty a suit if you can.',
      seconds: 90,
      isJudgement: false,
    ),
    'partner-rules': (
      lesson: ChoiceLesson.partnerRules,
      tip:
          'The J♦ holder is the picker\'s secret partner. Chop only when all '
          'six cards you keep are trump, with the Q♣.',
      seconds: 60,
      isJudgement: false,
    ),
    'count': (
      lesson: ChoiceLesson.count,
      tip:
          'Each trump 5 · Q♣ +4 · 7♦ Q♠ +2 · red queens, fail aces and tens '
          '+1 · K♦ 9♦ 8♦ −1. Leave out the J♦.',
      seconds: 150,
      isJudgement: false,
    ),
    'bury-close': (
      lesson: ChoiceLesson.buryClose,
      tip: 'Close calls: our AI\'s choice, from our research.',
      seconds: 0,
      isJudgement: true,
    ),
    'chop': (
      lesson: ChoiceLesson.chop,
      tip:
          'Count the six you keep, as for picking. Our AI chops at 31, 33, '
          '32 or 31 by seat.',
      seconds: 0,
      isJudgement: true,
    ),
    'timid-table': (
      lesson: ChoiceLesson.timidTable,
      tip:
          'Timid: all three others would wait for about five trumps. Then '
          'every seat needs 20; with the J♦ 23, 24, 23 and 21.',
      seconds: 150,
      isJudgement: false,
    ),
    'trick-points': (
      lesson: ChoiceLesson.trickPoints,
      tip: 'A 11 · 10 10 · K 4 · Q 3 · J 2. The picking side needs 61.',
      seconds: 90,
      isJudgement: false,
    ),
    'trump-count': (
      lesson: ChoiceLesson.trumpCount,
      tip: 'There are 14 trump. Watch who can\'t follow a trump lead.',
      seconds: 90,
      isJudgement: false,
    ),
    'partner-find': (
      lesson: ChoiceLesson.partnerFind,
      tip: 'The J♦ is trump. Fail on a trump lead means no trump, so no J♦.',
      seconds: 45,
      isJudgement: false,
    ),
    'leading': (
      lesson: ChoiceLesson.leading,
      tip: 'Classic play: the picker leads trump, defenders lead fail.',
      seconds: 60,
      isJudgement: false,
    ),
    'schmear': (
      lesson: ChoiceLesson.schmear,
      tip:
          'When your side has the trick won, load it with points: an ace, a '
          'ten, or else a king.',
      seconds: 60,
      isJudgement: false,
    ),
    'steal': (
      lesson: ChoiceLesson.steal,
      tip:
          'Stealing is going alone, without the blind. Steal only when all '
          'six are trump, with the Q♣.',
      seconds: 60,
      isJudgement: false,
    ),
    'doubles': (
      lesson: ChoiceLesson.doubles,
      tip: 'A doubles hand pays twice as much, never more.',
      seconds: 60,
      isJudgement: false,
    ),
    'leaster': (
      lesson: ChoiceLesson.leaster,
      tip: 'Everyone passed: the fewest points wins (with a trick taken).',
      seconds: 60,
      isJudgement: false,
    ),
    'scoring-defender': (
      lesson: ChoiceLesson.scoringPerDefender,
      tip: 'All +3 · 91+ +2 · 61–90 +1 · 31–60 −2 · 30 or less −4 · none −6',
      seconds: 60,
      isJudgement: false,
    ),
    'scoring-2v2': (
      lesson: ChoiceLesson.scoringTwoVsTwo,
      tip: 'Picker and partner each get it; each defender pays it.',
      seconds: 90,
      isJudgement: false,
    ),
    'scoring-alone': (
      lesson: ChoiceLesson.scoringAlone,
      tip: 'Alone: three times as much, from each of the three defenders.',
      seconds: 90,
      isJudgement: false,
    ),
    'scoring-doubles': (
      lesson: ChoiceLesson.scoringDoubles,
      tip: 'Doubles: twice as much.',
      seconds: 90,
      isJudgement: false,
    ),
    'scoring-no-trick': (
      lesson: ChoiceLesson.scoringNoTrick,
      tip: 'No trick: pay 4 to everyone, never doubled.',
      seconds: 90,
      isJudgement: false,
    ),
  };

  /// The training path, with each learner's progress kept in [learners]
  /// and, while [session] is signed in, with the account too. Signed out,
  /// [signInNote] remembers whether the player skipped the sign-in note.
  Widget training(
    ISettingsStore learners, {
    String? Function()? session,
    ISettingsStore? signInNote,
  }) {
    final sync = HttpTrainingSync(server);
    final current = session ?? () => null;
    return TrainingGate(
      device: learners,
      sync: sync,
      merge: const LearnerMerge(),
      session: current(),
      child: () => TrainingScreen(
        book: LearnerBook(SyncedSettingsStore(learners, sync, current), [
          for (final l in trainingLessons) l.id,
        ], optional: optionalLessons),
        openLesson: _lesson,
        signInNote: current() == null ? signInNote : null,
      ),
    );
  }

  Widget _lesson(String id, void Function(int stars) onFinished) {
    const training = TrainingFactory();
    final config = GameConfig.spitzer4();
    IShuffler shuffler() => RandomShuffler(Random());
    if (id == 'ready') {
      return ReadyScreen(
        onFinished: onFinished,
        onPlay: (context) async {
          final controller = offline(rounds: 1);
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TableScreen(controller: controller),
            ),
          );
          controller.dispose();
        },
      );
    }
    if (_choiceLessons[id] case final lesson?) {
      final isJudgement = lesson.isJudgement;
      final limit = Duration(seconds: lesson.seconds);
      return ChoiceScreen(
        title: trainingLessons.firstWhere((l) => l.id == id).title,
        tip: lesson.tip,
        drill: training.choice(config, shuffler(), lesson.lesson),
        again: () => training.choice(config, shuffler(), lesson.lesson),
        rater: isJudgement
            ? training.agreementRater(2)
            : training.starRater(limit),
        limit: isJudgement ? null : limit,
        isJudgement: isJudgement,
        onFinished: onFinished,
      );
    }
    if (id == 'trump-fail') {
      const limit = Duration(seconds: 40);
      return TrumpFailScreen(
        drill: training.trumpFail(config, shuffler()),
        again: () => training.trumpFail(config, shuffler()),
        rater: training.starRater(limit),
        limit: limit,
        onFinished: onFinished,
      );
    }
    if (id == 'follow') {
      const limit = Duration(seconds: 60);
      return FollowScreen(
        drill: training.follow(config, shuffler()),
        again: () => training.follow(config, shuffler()),
        rater: training.starRater(limit),
        limit: limit,
        onFinished: onFinished,
      );
    }
    if (id == 'trick') {
      const limit = Duration(seconds: 45);
      return TrickScreen(
        drill: training.trick(config, shuffler()),
        again: () => training.trick(config, shuffler()),
        rater: training.starRater(limit),
        limit: limit,
        onFinished: onFinished,
      );
    }
    if (id == 'points') {
      const limit = Duration(seconds: 60);
      return PointsScreen(
        drill: training.points(config, shuffler()),
        again: () => training.points(config, shuffler()),
        rater: training.starRater(limit),
        limit: limit,
        onFinished: onFinished,
      );
    }
    final (stage, tip) = switch (id) {
      'strength-fail' => (
        StrengthStage.failSuit,
        'In a fail suit: A, then 10, then K, then 9.\nTens beat kings!',
      ),
      'strength-diamonds' => (
        StrengthStage.lowDiamonds,
        'Low diamonds go just like a fail suit:\nA, 10, K, 9, 8.',
      ),
      'strength-jacks' => (
        StrengthStage.jacks,
        'Jacks: ♣ ♠ ♥ ♦ (Chocolate Shakes Help Digestion).\n'
            'Any jack beats any diamond.',
      ),
      'strength-queens' => (
        StrengthStage.queens,
        'Queens: the same order, ♣ ♠ ♥ ♦.\nAny queen beats any jack.',
      ),
      'strength-seven' => (
        StrengthStage.sevenOfDiamonds,
        'The 7♦ is the second-strongest card.\nOnly the Q♣ beats it.',
      ),
      'strength-showdown' => (
        StrengthStage.trumpShowdown,
        'Q♣, 7♦, then queens, then jacks,\n'
            'then A 10 K 9 8 of diamonds.',
      ),
      _ => (
        StrengthStage.mixed,
        'Any trump beats any fail card.\nThe same fail suit: A, 10, K, 9.',
      ),
    };
    const limit = Duration(seconds: 30);
    final title = trainingLessons.firstWhere((l) => l.id == id).title;
    return StrengthScreen(
      title: title,
      tip: tip,
      drill: training.strength(config, shuffler(), stage),
      again: () => training.strength(config, shuffler(), stage),
      rater: training.starRater(limit),
      limit: limit,
      onFinished: onFinished,
    );
  }

  IShareText shareText() => const ShareText();

  IClipboard clipboard() => const SystemClipboard();

  /// Sits down at a daily-match hand: the server has already seated the
  /// player, so its token is remembered and the seat taken back. No helps.
  Future<TableController> daily(DailyTicketDto ticket) async {
    _seats.remember(ticket.code, ticket.token);
    final client = await lobby().sitDown(ticket.code, 'You');
    return TableController(
      client,
      const AiFactory().createAdvisor(GameConfig.daily()),
      tableCode: ticket.code,
      pace: _pace,
      feedback: HttpFeedbackSender(server),
      areHelpsAllowed: false,
      handReviews: _handReviews(ticket.code),
    );
  }

  /// Sits down at a human ranked match: the server has already seated the
  /// player. No helps, and its invite link is the match's own.
  Future<TableController> humanRankedTable(DailyTicketDto ticket) async {
    _seats.remember(ticket.code, ticket.token);
    final client = await lobby().sitDown(ticket.code, 'You');
    return TableController(
      client,
      const AiFactory().createAdvisor(GameConfig.spitzer4()),
      tableCode: ticket.code,
      inviteParameter: 'h',
      pace: _pace,
      feedback: HttpFeedbackSender(server),
      areHelpsAllowed: false,
      handReviews: _handReviews(ticket.code),
    );
  }
}
