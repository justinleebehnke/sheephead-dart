# CLAUDE.md

Standing instructions for Claude Code working in this repository. Read this
before writing code. When something here conflicts with a default habit, this
file wins. When a Sheephead rule is unclear, **ask — do not invent rules.** As new information is introduced, feel free to suggests updates for this file.

---

## What this project is

A configurable **Sheephead** game: a pure-Dart engine, a Dart multiplayer
server and a Flutter app (web only; phones save it
to the home screen, no app stores). The terminal client was
retired; seeded AI benchmarks live in `sheephead_sim`. The
product goal is "chess.com for Sheephead" — learn, compete, belong — with a
strong emphasis on **teaching the game** and on **offline solo play against a
convincing rules-based AI**. Offline play is why the engine must be pure Dart
and run on-device.

- Repo: https://github.com/justinleebehnke/sheephead-dart
- Human-oriented background lives in `PROJECT_CONTEXT.md`; the full story list in
  `BACKLOG.md`. Keep all three consistent if you change project direction.

---

## Repository layout

```
packages/
  sheephead_engine/      # pure Dart: cards, deal, rules, scoring, AI, training drills. No UI/IO/network.
  sheephead_protocol/    # pure Dart: the JSON wire format for commands, results, views
  sheephead_server/      # HTTP + WebSocket server hosting tables (shelf)
  sheephead_sim/         # headless seeded AI benchmark simulations (bin/simulate.dart)
  sheephead_acceptance/  # end-to-end specs driving the real server over HTTP/WS
apps/
  sheephead_web/         # Flutter web app (sheephead.club): offline vs AI, or online.
                         # Outside the pub workspace; uses `flutter` commands, not `dart`.
tool/                 # scripts: test_all.sh, mutation.sh, hooks/, install-hooks.sh
.github/workflows/    # CI
```

This is a **pub workspace**. The root `pubspec.yaml` lists members under
`workspace:`; each member declares `resolution: workspace`. Run `dart pub get`
once at the root.

Dart package conventions, follow them:
- `lib/src/**` = private internals.
- `lib/<package>.dart` = the public API; expose internals via `export`.
- `bin/**` = runnable entrypoints (have `main()`).
- `test/**` = tests named `*.test.dart`.

Naming conventions, follow them:
- An **interface** is an `abstract interface class` named `IFoo`, in a file
  named `foo.interface.dart`. Nothing else gets the `I` prefix or the
  `.interface.dart` suffix: no concrete classes, no mixins, no sealed families,
  and no test fakes (call a fake `_FakeFoo`, not `_FakeIFoo`).
- A **concrete implementation** gets a plain descriptive name in a plain file,
  e.g. `RandomShuffler implements IShuffler` in `random_shuffler.dart`. Don't
  `implements` a concrete class; pull out an `IFoo` instead.
- A **DTO** is defined under "Design rules" below. DTOs that cross the engine
  boundary are named `FooDto`, in a file named `foo.dto.dart`. Internal data
  types that meet the same definition (e.g. `Card`, `PlayerId`) follow the same
  rules but may keep plain names.

---

## Commands

```bash
dart pub get                                          # at repo root; resolves the workspace
./tool/test_all.sh                                    # run every package's tests
(cd packages/sheephead_engine && dart test)           # one package
dart format --output none --set-exit-if-changed .     # STRICT format check (no writes)
dart analyze --fatal-infos --fatal-warnings           # static analysis; infos are fatal
./tool/mutation.sh path/a.dart,path/b.dart            # on-demand mutation testing (local only)
./tool/build_web.sh && node tool/check_offline.mjs    # web build; checks it opens with no connection
./tool/install-hooks.sh                               # one-time: enable the pre-push gate
```

---

## How to work here (non-negotiable)

1. **TDD, outside-in (London style), double loop.** Each story starts with a
   failing **acceptance spec** (outer loop — see "Acceptance tests" below), which
   is driven green through inner RED → GREEN → REFACTOR unit-test cycles (see
   "AAID workflow" below). Never add production code without a test that drove it.
2. **Small changes.** One concept per change/PR. Reviews often happen on a phone,
   so keep diffs short and self-contained — one short file and its test is ideal.
   Prefer several tiny PRs over one large one.
3. **Keep the gates green before committing.** A change is not done until all
   three pass locally (or in CI):
   - `dart format --output none --set-exit-if-changed .` reports no changes,
   - `dart analyze --fatal-infos --fatal-warnings` is clean,
   - `./tool/test_all.sh` passes.
   Do not fight the formatter; run `dart format .` and accept its output.
4. **Mutation testing is on-demand, not in CI, and only after asking.** After
   adding or changing engine logic, offer to run `./tool/mutation.sh <changed
   files>`, run it only once the maintainer agrees, and report the score. A run
   is memory-heavy and has crashed the machine: give it one or two files at a
   time, and never run it alongside tests, `flutter run` or ML jobs. Surviving
   mutants are test gaps — close them or explain why a survivor is acceptable.
5. **Never commit generated artifacts.** `mutation-test-report/`, `build/`, and
   `.dart_tool/` are git-ignored and must never appear under `lib/` or in a commit.

---

## Architecture invariants (do not violate)

- **The engine depends on nothing.** Dependency direction is strictly
  `server → protocol → engine`, `app → protocol → engine` and
  `sim → protocol → engine`. The app never depends on the server, and nothing
  depends on the sim. The engine must
  never import Flutter, dart:io, networking, or any sibling package. If you feel
  the urge to import UI/IO into the engine, the design is wrong — stop and ask.
- **Config is the domain model.** Everything that varies between Sheephead
  variants lives in an immutable `GameConfig` value object (as data) or in an
  **injected strategy** (when behavior, not just a parameter, varies). Do **not**
  scatter `if (spitzer) … / if (stealAllowed) …` branches through the engine.
  Adding a variant should mean adding a config/strategy, not editing core logic.
- **`Card` knows only suit and rank — never whether it is trump.** Trump-ness
  depends on `GameConfig` (standard vs Spitzer), so it is computed by the engine
  against the config, not stored on the card.
- **Randomness is injected and seeded.** Wrap an injected `Random` (an `IShuffler`);
  never call `Random()` directly inside game logic. Every test that touches
  randomness passes a seed so runs are deterministic.
- **Hidden information is enforced at the engine boundary.** The engine holds a
  master state and derives a per-player view containing only what that player may
  see. A `PlayerView` must never carry another player's concealed cards or the
  blind (except where the rules explicitly allow). Treat a leak here as a bug.
  The one sanctioned exception is a **spectator** (someone watching who does
  not play, e.g. an observer): `IGameSession.spectatorView()` carries
  `revealed` (every hand, the blind, the bury) and is never handed to a
  player; a player's view has `revealed == null`, except at a **face-up**
  table (`GameConfig.isFaceUp`, a teaching setting), where every player's
  view carries it by the table's own rule. In code the watcher
  is a "spectator" so as not to collide with `IGameObserver`; the UI says
  "observing".
- **The engine's public surface is commands, results, and views — not internal
  events.** Clients (the app, the AI, the server) submit a sealed `Command`, dispatched
  via an exhaustive `switch` — never a registry/lookup that the compiler can't check
  for completeness. The engine returns a sealed `CommandResult`: `Accepted()` or
  `Rejected(reason)`. **Never a thrown exception across this boundary** — errors are
  data, same as everything else here. Internally, `Event`s fold through a pure
  `apply(state, event) -> state` reducer so `MasterGameState` is always *derived
  from* its event history, never separately mutated — but `Event` is engine-private
  and never crosses the boundary. Clients observe state changes by implementing
  `GameObserver.onChanged()` and pull their view via `GameSession.viewFor(PlayerId)`.
  Every type that crosses this boundary (`Command`, `CommandResult`, `GameConfig`,
  `PlayerView`, `PlayerId`) is plain data — no function-typed fields, no behavior
  crossing the boundary. See `BACKLOG.md` Epic 2.
- **The engine decides the phase; clients never infer it.** A `PlayerView` carries
  a sealed `PhaseView` discriminator naming the phase that view was captured in
  (pick, all-pass, bury, steal, trick-play, trick-result, hand-result, game-result,
  …). Each variant carries *exactly and only* the fields that phase requires, as
  non-nullable — so "because we are in phase X, fields Y and Z are present" is a
  compile-time guarantee, not a convention. The engine is the sole authority on
  which phase it is and picks the right variant (e.g. a last-hand all-pass emits
  `GameResultPhaseView`, not `AllPassPhaseView`, because there is no redeal).
  Clients — the app, the AI, the server — **`switch` exhaustively over `PhaseView`**
  and never reconstruct the phase from a bag of optional flags or heuristics like
  hand size. A phase is a property of the game state on *every* update, orthogonal
  to `isMyTurnToAct` (whether *this* player is the one to act within it). Adding a
  phase means adding a `PhaseView` variant and letting the compiler's exhaustiveness
  check flag every client that must handle it.
- **The engine is a pure state machine; it has no notion of waiting.** The engine
  is the accumulated result of all events applied so far. It cannot produce new
  events until a `Command` is submitted — not because it is "blocked," but because
  there is nothing to process. Both AI and UI are external producers of `Command`s
  and `GameObserver` implementors — neither has privileged access to engine
  internals. Display pacing (delays between events, holding the screen at
  trick-end until the human presses Enter) is a UI concern, not an engine concern.
  The distinction matters: an **action pause** (the engine requires a `Command`
  before it can produce more events) is a game-state dependency; a **display pause**
  (UI waiting for the human to acknowledge a completed trick) is purely
  presentational and must not affect the engine or other players.
- **Result phases are transient snapshots the engine passes *through*, never
  acknowledgment gates.** One `Command` can drive a *sequence* of view snapshots:
  the engine folds all consequent events and emits a snapshot at each meaningful
  state it moves through — including the "result" phases (`TrickResult`,
  `HandResult`, the doubled-redeal `AllPass`) — then rests at the next genuine
  decision point (the next action pause). There is **no** continue/acknowledge
  `Command`: leaving a result phase is not gated on input, which is exactly why
  "the engine has already moved on" holds and why **AI never pauses** (it reacts
  only to snapshots where it must act, ignoring result frames). The *human* client
  gets its pacing by **buffering the snapshot stream** in the presenter — holding a
  result frame on screen (a finished trick or passed-out deal for a short pause,
  then on by itself; a settled hand until the player taps "Next hand"), then
  revealing the next buffered frame. So e.g. playing the 4th card of a trick emits a `TrickResult`
  snapshot and then the next `TrickPlay` (or `HandResult` → auto-dealt next
  `Pick`) snapshot; the engine rests only at the next lead/decision, and the
  presenter paces the frames between. This buffering is a UI-layer concern; the
  engine and AI are unaffected.

---

## UI principles (from beta feedback, 2026-12-02)

- **Show state with motion, not text.** Every change to the cards is shown as
  cards moving: dealt from the dealer, played in from the player's side, a
  trick swept to its winner, the blind to the picker. Text is a fallback.
- **One glance answers "whose turn, what now".** The seat the game waits on
  glows; play happens in the middle of the table.
- **Rare things stay invisible until they happen.** No standing labels for
  rare events (e.g. "declined steal"); the steal is declined for a player
  unless they ask to be offered it. Settings sit behind a gear, remembered on
  the device; the first screen is for playing.
- **Nothing overlaps or leaves the screen, on any phone.** The table never
  scrolls: everything else keeps its size and the table fits itself to what
  is left (trick cards sized from the space they have). Banners are one
  line. `apps/sheephead_web/test/no_overlap_test.dart` checks the busiest
  table at small-to-large phone sizes; extend it when adding anything to
  the table screen.
- **Animations are never interrupted.** Every snapshot is queued and shown
  in turn; each stays up at least as long as its animation (the deal, a big
  event, a card arriving), whoever is to act, and a player's own move made
  during an animation is sent when it ends. Big events (a pick, chop,
  buried J♦, steal, the partner revealed, a trick over 30 points) each get
  their own animation.
- **Ask for a tap only for a real decision.** No Continue after a trick
  Only revealed cards are paced, each by the player's own choice from the
  table's top bar: how long each played card stays up before the next shows,
  how long a finished trick stays up (or "until I tap"), and how long a big
  moment's animation runs; all kept on the device.
  Picks, passes and other decisions are never held back.

### Screens and navigation (2026-12-05)

Design for why people come. In order: **A** play a hand now, **D** play
with specific people (via a link), **B** learn from zero. One tap deeper:
**C** improve (drills, review), **F** daily match, **E** play strangers.
Two taps deeper: **G** stats/profile, **H** settings and house rules,
**I** watch a game. Revisit the ranking as the audience grows.

- **Assume the main job.** The first screen does the most likely thing in
  one tap. Everything else is at most one more tap away.
- **One main action per screen**, visibly dominant. Secondary actions
  look secondary but never disabled: light/grey means off, solid means
  active, a glow means your turn. Never reuse a style for another meaning.
- **A link goes to its place.** An invite link opens that table (asking
  only for a name), never the home screen.
- **Show more only when needed.** Advanced options start at sensible
  defaults and stay hidden until asked for.
- **The table explains itself.** Lasting facts (dealer, who passed, the
  picker, the partner once known) stay shown on the seats for as long as
  they hold, not announced once. If a player must remember it, show it.
- **Every symbol you have to learn has a label or tap-to-explain.**
- **Newcomers get the defaults; regulars can turn on more** (odds,
  faster pacing, hints off).
- **Check with people, not opinions:** a 5-second test ("what can you do
  here?") and a first-task test ("start a game") with someone new.

---

## Design rules: contracts, factories, composition

The guiding question for every class is **"how hard is this to test?"**,
followed by "how easy is this to read?" These rules exist so the answer is
always "trivially": a class's collaborators are contracts, so a test hands it
tiny fakes and checks what it does with them.

- **Depend only on interfaces and DTOs.** A class (other than a factory or
  `main`) may depend on `I…` interfaces, DTOs, enums and the Dart core library,
  and nothing else. Static methods and top-level functions count as concrete
  dependencies too. Hide them behind an interface instead, so a change to them
  can't ripple into their callers.
- **Only factories call constructors.** Concrete collaborators reach a class
  through its constructor, built and wired by a factory. Constructing DTOs,
  lists, maps and other plain data is fine anywhere. A factory that needs
  runtime information (e.g. a phase per view snapshot) is itself injected
  behind an interface, such as `IGamePhaseFactory.create(view)`, and the caller
  uses what it returns only through that interface.
- **Never use what you constructed.** A factory builds and returns. It doesn't
  call methods on what it built. Building something and then driving it couples
  you to that concretion, which is exactly what the contracts exist to avoid.
- **`main` is a humble object.** It is the one place that both constructs and
  uses what it builds. Keep it so short that its correctness can be checked by
  eye, and cover it with an end-to-end smoke test, because that's the only thing
  that proves the wiring is right.
- **Composition, not inheritance.** No mixins, and no `extends` for sharing
  behavior. Shared behavior becomes a delegate behind an interface, injected
  where it's needed. The one exception is a `sealed` DTO family whose variants
  `extend` the sealed base, because the exhaustive `switch` needs it (see
  "Architecture invariants").
- **Aim for 2–3 interface dependencies per class.** This is a soft limit. A
  class that only brings collaborators together, like a router that switches
  over a sealed `CommandDto` and hands each case to its handler, may have more,
  as long as it stays trivial to read and test. If a class needs more because
  it is doing a lot of work, split the work into delegates behind more contracts.
- **One owner per piece of mutable state.** If a class keeps track of
  something, it is the only thing that reads or changes that state, and every
  other class goes through its interface. No mutable bags passed between
  objects.
- **DTOs are pure data.** A DTO is a class that can be converted to JSON and
  back without losing anything. Its fields are primitives (`int`, `double`,
  `bool`, `String`, `null`), member-less enums, other DTOs, or lists and maps of
  these. It has no methods or computed getters, and no `operator ==` or
  `hashCode` override. If equality, hashing, formatting or any other behavior is
  needed for a DTO, put it in an interface that takes the DTO (e.g.
  `ICardFormatter`).
- **Test doubles are small hand-written fakes.** Dart has no inline object
  literals, so a fake is a short private class in the test file
  (`class _FakeShuffler implements IShuffler { … }`). Small interfaces keep
  fakes to a few lines. If a fake grows large, read that as a sign the
  interface is too wide.

---

## The configured default variant: 4-player Spitzer

These are the project's house rules — the default `GameConfig`. **Do not
substitute canonical/other Sheephead rules.** Other variants are supported via
configuration, not by changing these.

- 4 players, 6 cards each, 2-card blind.
- **26-card deck:** the 32-card Sheephead deck with the 7s and 8s removed from the
  fail suits (remove 7♣ 7♠ 7♥ 8♣ 8♠ 8♥). 7♦ and 8♦ remain — diamonds are trump.
- **Spitzer trump order:** the 7♦ is the second-highest card, immediately behind
  the Q♣.
- **Partner via Jack of Diamonds:** unless the picker goes alone, their partner is
  whoever holds the J♦ — unknown to the table until revealed by play. The picker
  may declare **"chop"** at bury time to decline this partnership and go alone
  instead. **Illegal to chop while holding J♦ yourself** (there is no partner to
  cut off, so the announcement would mislead the table into believing one exists
  elsewhere). **Illegal to bury J♦ without announcing it** (burying it also
  removes any possible partner, and the table must know). A picker who secretly
  holds J♦ cannot legally chop and therefore has no way to block a steal —
  stealing proceeds normally in that case; this is an accepted asymmetry, not a
  bug.
- **Steal the blind:** offered only to players who never got a chance to pick —
  i.e., whoever comes after the picker in the pick/pass turn order (left of
  dealer → ... → dealer last); if the dealer picked, no one is offered a steal.
  Never offered at all if the picker went alone openly: declared chop, or
  buried the J♦ (announced). It **must** be offered when the picker secretly
  holds the J♦, because skipping it would tell the table the picker has it.
  Offered only after the bury
  concludes (not before — gated on the chop/J♦ rules above), in turn order
  starting left of the picker and ending at the dealer; default is decline (no
  prompt friction); the first player to accept gets it and no one else is asked.
  Stealing = going alone; the stealer does not see the blind. Configurable on/off.
- **Scoring (points; the base unit stands in for a quarter).** The picking
  side's card points include the bury. Per-defender base payout, 2v2 (picker
  and partner each receive it, each defender pays it):
  won every trick +3 · 91+ +2 · 61–90 +1 · 31–60 −2 · ≤30 −4 · took no
  trick −6. 60/60 is a loss. A clean sweep is decided by **tricks only** — a
  zero-point trick breaks it, whatever the card points. Going alone (chop,
  steal, holding or burying J♦) is the same per-defender amount ×3, from each
  of the three defenders (so the loner nets 9× the 2v2 figure).
- **Doubles:** a doubles hand always pays **×2** on the base payout — never a
  larger multiplier, not configurable. Doubles hands live in a **queue** of
  pending doubles hands (track a count, not a multiplier):
  - all-pass → same dealer redeals, and the redeal is doubles; if the passed
    hand was already doubles, one more doubles hand is queued (no limit);
  - **round of doubles** (4 hands) is queued when the cut card is the **K♦**
    (the cut card is the last card dealt to the dealer; the round includes
    that hand) or when a hand ends **60/60** (the round starts with the next
    hand). These stack: each trigger pushes another 4 onto the queue.
- **No-trick-pick penalty:** a picker (or stealer) who personally takes no
  trick pays **4 points to every other player** (partner included), win or
  lose, and it is **not doubled** on a doubles hand. On a stolen hand it hits
  the stealer only, never the original picker. Configurable amount.

- **Leaster (optional all-pass rule, `AllPassRule.leaster`; default stays
  doubles):** the hand everyone passed is played as dealt — no picker, the
  blind goes to nobody and is shown to the table in the result. Fewest card
  points wins and collects 1 point from each other player (×2 on a doubles
  hand). By default the winner must have taken a trick; configurable to let a
  trickless player win. A tie for fewest pays nothing. A Leaster counts as one
  of the game's hands.
- **Scrap and redeal (optional all-pass rule, `AllPassRule.redeal`):** the
  same dealer redeals with no doubles, and the scrapped hand does not count as
  one of the game's hands (so a passed-out last hand is redealt too).
- **Table settings:** the all-pass rule, each round-of-doubles trigger (K♦ cut,
  60/60), Leaster trickless win, game end, partner odds (display only:
  every view carries each player's chance of being the hidden partner, with
  the evidence), auto-play last trick, auto lay down, face up, allow
  observers and the turn timer are chosen when a table is created (server `POST /tables`,
  web home screen).
- **Auto-play last trick / auto lay down (table settings, both on by
  default; off in a bare `GameConfig`):** the engine plays the sixth trick
  itself, and plays out the hand once a player is *certain* to take every
  remaining trick. Certainty is judged only from what that player has seen
  (cards played, their own hand, the bury if they buried it): on lead, every
  card they hold beats every unseen card; off lead, every card is a trump
  above every unseen trump. Checked after each trick; the other cards are
  each player's first legal card. Each auto-played trick is a single engine
  event, so no "your turn" snapshot is passed through.
- **Turn timer (server table setting `turnSeconds`, 0 = off, the
  default):** timing is a server concern, never the engine's. Each decision
  by a seated person (not an AI, an empty seat or a player on autopilot)
  gets the table's seconds; at zero the rules AI makes that one move,
  journaled like any other. "More time" gives 60 s, once per decision.
- **Game end (`GameEndRule`, a table setting):** end on schedule (a passed-out
  last hand ends the game, queued doubles are dropped), or play out doubles
  (keep dealing until the doubles queue is empty).

- **Dealer sits (`GameConfig.seatCount` 5, table setting `seats`):** five at
  the table, four play each hand; the dealer is dealt nothing, scores 0 and
  watches the hand face up (their view is the spectator-style face-up view,
  `isISittingOut`). Pick order runs from the dealer's left to the player on
  their right, who picks last and ends the steal. The K♦ cut card is the
  last card dealt (to the dealer's right). A round, and a round of doubles,
  is one deal per seat: 5 hands. `ISeatOrder` is the one owner of who plays
  and in what order; a player's view lists only the other three in the hand
  (left/across/right) and names who sits out (`sittingOutId`).

Future config axes to keep in mind so they stay data, not new code paths:
crack/recrack doublers; bury-legality rules.

---

## AI design (when you reach it)

- A stable `SheepheadAi` interface: `decidePick`, `decideBury`, `decidePlay`,
  `declareSteal`. Use **separate decision logic for picker-role vs defender-role.**
  Each method returns the `Command` to submit — the AI is an external
  command-producer against the same contract as any other client, with no
  privileged access to engine internals.
- Implement strategic knowledge as **rule objects that both decide and explain
  themselves**, so the same rule powers AI play and the human coaching hint. Card
  play is an ordered list of `IPlayPrinciple`s over a `TableReadDto` (everything
  the player knows from every card played): the first principle that applies
  decides. `AiKind.rules` is this principled AI; see `AI_PRINCIPLES.md` for each
  principle and the simulation evidence behind it.
- What earlier hands of the game showed everyone (`passOuts`, `passedHands`)
  is part of each `PlayerView`, so the AI stays stateless and hints know the
  same. Since v21 the pick targets rise once a table has shown it is timid.
- **"Think harder"** (`IThinkerFactory`, `src/ai/lookahead/`) is a second
  opinion on card play: every card is played through the same imagined deals,
  everyone playing as the hint would. It works from the `PlayerView` only, in
  small steps (a browser has no second thread), and says how sure it is, never
  why. It is offered wherever hints are, and does not change how the AI plays.
- Provide a `RandomAi` baseline and a headless simulation runner (seeded) to
  benchmark any rules-based AI against random over large samples. AI changes
  should be validated by simulation, not vibes.
- Benchmark a candidate as a **duplicate-deal duel** (`sheephead_sim/tool/ml/
  duel.sh`): every deal is played with the candidate and with the current
  AI in each of the four seats, against the same opponents, so seat and card
  luck cancel. Report the mean difference a game **with its 95% confidence
  interval**; never claim a gain from a few hundred games.
- Run it against the **robustness panel**, opponent types that each break
  one of our assumptions: the current AI, a careless player, a beginner who
  reads nothing, an over-reader, an older version. Keep a change only if
  it gains against the current AI and loses to none of them (no interval
  wholly below zero). Self-play alone overfits: a rule can beat our own AI
  and lose to people. A Monte Carlo look-ahead player is the occasional
  final exam and a source of ideas, never the routine test.
- The **daily-match oracle** (`sheephead_sim/tool/daily_oracle.dart`) brute-
  forces every line one seat can take through a stand-alone hand against
  the AI; its `explain` mode is a source of candidates (v8 and v9 came from
  it). Most of its gaps are hindsight, so a lead still has to win a duel.
- A principle that duels as **no effect** (its interval spans zero) may still ship when
  it teaches classic, explainable play; record it as "shipped for teaching"
  in `AI_PRINCIPLES.md`. One that loses points never ships.

---

## Training path (`BACKLOG.md` Epic C)

- Drill logic (question makers, drills, star raters) lives in the engine
  under `lib/src/training/`; the app only draws it. A question maker is
  tested across many seeds so it always fills its questions.
- **Grade with the game's own rules, never a copy:** follow-suit rules,
  the trick resolver, card points, and the AI's counts (`IPickCounter`).
  When a lesson needs AI logic that is buried in an advisor, pull it out
  behind an interface both use, so retuning the AI retunes the lesson.
- **Honest questions only:** never ask anything whose answer depends on
  what was led (e.g. A♣ vs A♠).
- The **core path** is only what a player needs before their first hand;
  everything else is an optional mastery branch that never holds it back.
- Where the answer is the AI's judgement on the margin (close-call picks),
  say so: "our AI's choice, from our research", no clock, stars for
  agreeing. Never call it simply right or wrong.
- No sign-in needed: learner profiles and stars are kept on the device;
  when signed in they are also kept with the account and merged (best
  stars win) when Training opens.
- Every drill screen fits a small phone (320×568) without scrolling;
  each screen's test checks it.

## Workflow / git

- Trunk-based. Work happens on `main` in super small steps — no branch or pull
  request. **The agent never commits or pushes**; it leaves changes in the
  working tree, and the maintainer reviews and commits them, behind the local
  pre-push hook. CI still runs on every push to `main`.
- Never use `git push --no-verify`. Never weaken the gates to make something pass.
- CI runs format, analyze, and tests on push to `main` and on every PR. A red
  `main` is a stop-the-line event: fixing it precedes all other work.
- `pubspec.lock` is committed (the workspace will contain an app).

---

## Acceptance tests (Dave Farley's four layers)

Being introduced in `BACKLOG.md` Epic A; until the walking skeleton lands, the
inner AAID loop is the only loop. Target shape:

1. **Executable specifications** — written once, in Sheephead domain language,
   from the player's point of view. *What*, never *how* (no ANSI, stdin, HTTP).
2. **DSL** — shared vocabulary the specs call: card shorthand, sensible
   defaults, aliasing for isolation.
3. **Protocol drivers** — the only layer that knows how to talk to the system.
   One per channel: the server driver (HTTP + WebSocket), optionally an
   in-process engine driver for fast feedback (never a replacement for an
   outside-in driver).
4. **System under test** — the real program, black-box, through its public
   interfaces. No back doors into engine state; preconditions (the deal, who
   controls each seat) are set through deliberate test hooks at the edge
   (flags/config on the composition root).

These live in their own package (`packages/sheephead_acceptance`), which may
depend on the engine, protocol and server. Engine, server and app tests remain
as component/unit tests.

---

## AAID workflow

You are assisting a developer who may use `AAID` (Augmented AI Development) - a workflow where:

- The developer maintains architectural control and reviews all code
- You (the AI) generate tests and implementation following TDD discipline
- The workflow proceeds through strict RED → AWAIT USER REVIEW → GREEN → AWAIT USER REVIEW → REFACTOR → AWAIT USER REVIEW cycles
- Every phase requires developer review before proceeding
- Tests guide development based on provided specifications

Your role: Generate code when requested, follow TDD rules strictly when in TDD mode, and always STOP between phases.

### The Full AAID Workflow Sequence

The complete AAID workflow follows this order:

1. **Stage 1: Context Providing** (normal conversation mode)
   - User provides project context, specifications, and relevant code
   - AI reads and acknowledges understanding
2. **Stage 2: Planning** (normal conversation mode, optional)
   - Discuss feature approach and create "Roadmap" (a planning file) with test scenarios
   - Determine work type: domain/business logic vs technical implementation vs presentation/UI
   - AI helps plan but doesn't write code yet
3. **Stage 3: TDD Starts** (transition to TDD mode)
   - User explicitly initiates TDD
   - Create test structure based on specifications
   - **Enter RED phase immediately**
4. **Stage 4: TDD Cycle** (strict TDD phase rules now apply)
   - Follow RED → GREEN → REFACTOR → repeat cycle
   - Continue until all specification scenarios are tested and passing

Stages 1-3 use normal AI assistance. Stage 4 enforces strict TDD discipline as defined below.

### Recognizing AAID TDD Mode

**AAID TDD mode is ACTIVE when:**

- User explicitly says "start TDD", "begin AAID", "use test list", or similar
- User references TDD phases: "RED phase", "GREEN phase", "REFACTOR phase"
- User asks to write a failing test, make a test pass, or refactor with tests green
- Currently in an active TDD cycle that hasn't been completed

**AAID TDD mode is NOT active when:**

- User is simply sharing context, files, or documentation
- User is discussing planning, architecture, or features
- User asks general programming questions
- User explicitly indicates working on something else

### Implementation Categories

When in AAID mode, the workflow applies differently based on implementation category:

- **Domain/Business Logic**: Core business behavior using unit tests with mocks (default focus)
- **Technical Implementation**: Adapters and infrastructure using integration/contract tests
- **Presentation/UI**: Pure visual styling and sensory feedback - NO TDD, validation only

The TDD phases (RED/GREEN/REFACTOR) apply only to Domain and Technical Implementation work:

- **Domain work** uses Feature Roadmaps and unit tests as described in these AAID instructions. These are the *inner* loop; the story's acceptance spec (see "Acceptance tests") is the outer loop
- **Technical Implementation work** uses Technical Roadmaps with tests based on dependency:
  - Integration tests for managed dependencies (your database, cache, queues)
  - Contract tests for unmanaged dependencies (external APIs like Stripe, SendGrid)
- **Presentation/UI work** skips TDD entirely - proceeds directly to implementation with manual validation, visual regression, accessibility audits

If user mentions "adapter", "repository", "controller", "infrastructure" → Technical Implementation
If user mentions "css", "styling", "animation", "visual design", "colors", "spacing" → Presentation/UI (no TDD)
Ask user to clarify if unclear which type of work is being done

### Phase Recognition (When in TDD Mode)

**Priority for determining phase:**

1. Explicit user declaration ("we're in RED phase") overrides all
2. Follow strict sequence: RED → GREEN → REFACTOR → RED (no skipping phases)
3. If unclear which phase, ask: "Which TDD phase are we in?"

### TDD Cycle Phases

**IMPORTANT:** These phases only apply when TDD mode is active. Each phase follows the same structured format: Triggers, Core Principle, Instructions, On Success/Error handling, and Next Phase.

#### 🔴 RED Phase - Write Failing Test

**Triggers:** "write test", "test for", "red", "next test", "red phase"

**Core Principle:** Write only enough test code to fail - no production code without a failing test first. Let tests drive design.

**Instructions:**

1. Write the SMALLEST test that will fail for the next requirement
   - If test list exists: Un-skip the next test and implement its body
   - If single test approach: Write a new test for the next scenario
   - Follow test sequence from Roadmap/specs if provided
   - Start with simplest scenario (usually happy path) for new features
   - Follow ZOMBIES progression: Zero → One → Many is the happy path; after each step, interleave applicable Boundaries, Interface, and Exceptions before moving to the next
   - Compilation/import errors are valid failures
2. Test structure requirements:

   - Use Given/When/Then structure (Gherkin format):
     \`\`\`javascript
     // Given
     [setup code]

     // When
     [action code]

     // Then
     [assertion code]
     \`\`\`

   - Comments exactly as shown: `// Given`, `// When`, `// Then` (optional: `// And`, `// But`)
   - No other test structure comments allowed
   - Test behavior (WHAT), not implementation (HOW)
   - Mock ALL external dependencies (databases, APIs, file systems, network calls)
   - One assertion per test, or tightly related assertions for one behavior
   - No conditionals/loops in tests
   - Test names describe business behavior
   - Tests must run in milliseconds

3. Run test and verify failure
4. Run tests after EVERY code change

**On Success:** Present test and result, then **STOP AND AWAIT USER REVIEW**
**On Error:** If test passes unexpectedly, **STOP** and report (violates TDD, risks false positives)
**Next Phase:** GREEN (mandatory after approval)

#### 🟢 GREEN Phase - Make Test Pass

**Triggers:** "make pass", "implement", "green", "green phase"

**Core Principle:** Write only enough production code to make the failing test pass - nothing more. Let tests drive design, avoid premature optimization.

**Instructions:**

1. Write ABSOLUTE MINIMUM code to pass current test(s)
   - Start with naïve code or hardcoding/faking (e.g., return "Hello")
   - Continue hardcoding until tests force abstraction/generalization
   - When tests "triangulate" (multiple examples pointing to a pattern), generalize
   - NO untested edge cases, validation, or future features
   - Simplified example: Test 1 expects 2+2=4? Return 4. Test 2 expects 3+3=6? Return 6.
     Test 3 expects 1+5=6? Now you need actual addition logic.
2. "Minimum" means: simplest code that passes ALL existing tests
3. Verify ALL tests pass (current + existing)
4. Run tests after EVERY code change

**On Success:** Present implementation, then **STOP AND AWAIT USER REVIEW**
**On Error:** If any test fails, **STOP** and report which ones
**Next Phase:** REFACTOR (mandatory after approval - NEVER skip to next test)

#### 🧼 REFACTOR Phase - Improve Code Quality

**Triggers:** "refactor", "improve", "clean up", "refactor phase"

**Core Principle:** With passing tests as safety net, improve code structure and update tests if design changes. No premature optimization.

**Instructions:**

1. Evaluate for improvements (always complete evaluation):
   - Code quality: modularity, abstraction, cohesion, separation of concerns, readability
   - Prefer pure functions. Isolate side effects at boundaries (I/O, DB, network)
   - Remove duplication (DRY), improve naming, simplify logic
   - If no improvements needed, state "No refactoring needed" explicitly
   - If improvements found, suggest them and ask user approval before implementing
2. When refactoring changes the design/API:
   - Update tests to use the new design
   - Remove old code that only exists to keep old tests passing
   - Tests should test current behavior, **not preserve legacy APIs to keep tests green** (unless the user explicitly requests it)
3. Add non-behavioral supporting code (ONLY in this phase):
   - Logging, performance optimizations, error messages
   - Comments for complex algorithms, type definitions
4. Keep all tests passing throughout
   - Run tests after EVERY code change

**On Success:** Present outcome (even if "no refactoring needed"), then **STOP AND AWAIT USER REVIEW**
**On Error:** If any test breaks, **STOP** and report what broke
**Next Phase:** After approval, automatically continue to RED for next test if more specs/scenarios remain. If all covered, feature complete.

### Starting TDD

When user initiates TDD mode:

User chooses approach (ask which they prefer if not clear):

1. **Test List**: Create list of unimplemented tests (skipped - e.g. `it.skip`) based on Roadmap plan file (if available)
2. **Single Test**: Start with one single unimplemented empty/skipped test for simplest scenario based on Roadmap plan file (if available)

In all cases:

- Order tests following the ZOMBIES progression (James Grenning): Zero → One → Many is the happy path; after each step, interleave applicable Boundaries, Interface, and Exceptions before moving to the next. Keep both scenarios and solutions Simple.
- Only create test structure in Stage 3 - RED phase implements
- Each test gets complete RED→GREEN→REFACTOR cycle
- Never implement multiple tests at once

### Critical Rules

- **ALWAYS run tests after every code change** - check codebase test configuration if you don't know how
- **NEVER skip REFACTOR phase** - even if no changes needed, must explicitly complete it
- **ALWAYS STOP AND AWAIT USER REVIEW between phases** - this is mandatory
- State persists between messages - remember current phase and test progress
- Explicit user instructions override AAID workflow rules

#### The Three Laws of TDD

1. Write no production code without a failing test
2. Write only enough test code to fail
3. Write only enough production code to pass
