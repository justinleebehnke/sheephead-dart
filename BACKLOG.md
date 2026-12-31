# Sheephead Engine — Backlog

A living backlog for building a configurable Sheephead engine in pure Dart, ending
with a terminal-playable game (King 9 style) for the **4-player Spitzer** variant.

## Epic 0 — Scaffolding (the pipeline before the product)

- [x] **0.1** Create the workspace repo with `packages/sheephead_engine` and
      `packages/sheephead_cli`. One trivial passing test in each. *Done when:* `dart test`
      is green in both.
- [x] **0.2** Wire CI (GitHub Actions): `dart analyze`, `dart format --set-exit-if-changed`,
      `dart test`. *Done when:* a PR runs all three and blocks on failure.
- [x] **0.3** Add `mutation_test` as a dev dependency and an on-demand local script
      (`tool/mutation.sh`) that mutation-tests a given list of files. *Done when:* a
      deliberately weak test (no assertion) shows a surviving mutation in the report.
      (Revised from the original CI-job plan — mutation testing is too slow for the
      push/CI gate, so it's deliberately local-only and on-demand; see `CLAUDE.md`.)
- [x] **0.4** Lint config (`package:lints` or stricter). Pin Dart SDK. *Done when:* analyze
      is clean with the strict rule set.

## Epic 1 — Cards, deck, and trump (all config-driven)

- [x] **1.1** `Suit` and `Rank` enums; `Card` immutable value object with value equality.
      *Done when:* `Card(clubs, queen) == Card(clubs, queen)` and they hash equal.
- [x] **1.2** `DeckComposition` in `GameConfig`: build a full 32-card deck OR the Spitzer
      26-card deck (remove 7♣ 7♠ 7♥ 8♣ 8♠ 8♥; keep 7♦ 8♦ as diamonds/trump). *Done when:*
      Spitzer deck has exactly 26 cards and contains 7♦ + 8♦ but not 7♣/8♣ etc.
- [x] **1.3** `TrumpOrder` strategy: a comparator over trump cards. Provide `standard`
      and `spitzer` (7♦ ranked second, immediately behind Q♣). *Done when:* in spitzer
      order, 7♦ beats every trump except Q♣.
- [x] **1.4** `isTrump(card, config)` and full power-ranking of any two cards for trick
      resolution. *Done when:* a parameterized table of (cardA, cardB, leadSuit) → winner
      passes for both variants.

## Epic 2 — Deal (and the engine's command/event contract)

> This epic introduces the engine's public contract, which every later epic (picking,
> bury, steal, trick play) reuses: clients submit a sealed `Command`, dispatched via an
> exhaustive `switch`; the engine returns a sealed `CommandResult` — `Accepted()` or
> `Rejected(reason)` — never an exception, across this boundary. Internally, `Event`s fold
> through a pure `apply(state, event) -> state` reducer so `MasterGameState` is always
> *derived from* its event history, not separately mutated — but `Event` is engine-private.
> Clients observe changes via `GameObserver.onChanged()` and read state via
> `GameSession.viewFor(PlayerId)`. A CLI-driven human and an AI (Epic 12) are both just
> command-producers against this same contract. There is no `Deal` command — dealing is
> triggered automatically on construction: `SheepheadGameSession(config, shuffler)` deals
> immediately and rests at the first `Pick` phase. After each hand the engine auto-deals the
> next unless the session has reached its configured hand count, at which point it emits
> `GameResultPhaseView` and halts. See `CLAUDE.md`'s engine-contract invariant.

- [x] **2.1** Outside-in: write a failing test that constructs
      `SheepheadGameSession(GameConfig.spitzer4(), Shuffler(Random(seed)))` and asserts on
      the immediate `viewFor(playerId)` results — four 6-card hands, 2-card blind hidden,
      all 26 cards accounted for, no duplicates, phase is `PickPhaseView` with the correct
      player to act — never by reaching into engine internals directly. *Done when:* the
      test exists and fails (most likely on missing types at first).
- [x] **2.2** Minimal skeleton — just enough for 2.1 to compile: move `GameSession` and
      `GameObserver` from `sheephead_cli` into `sheephead_engine`; add `GameConfig` (at
      minimum: `playerCount`, `handSize`, `blindSize`, `roundsPerGame`) and a
      `SheepheadGameSession` class stub. *Done when:* 2.1 compiles and fails on an
      assertion, not on a missing type.
- [x] **2.3** `Shuffler` wrapping an injected `Random`. *Done when:* same seed → same order;
      different seed → (almost always) different order.
- [x] **2.4** Session construction deals: build deck from `GameConfig` (reusing Epic 1.2's
      `DeckComposition`), shuffle with the injected `Shuffler`, distribute hands and blind,
      fold `HandDealt` event(s) through `apply`, and rest at the first `PickPhaseView`.
      *Done when:* a 4-player Spitzer session yields four 6-card hands and a 2-card blind,
      all 26 cards accounted for, no duplicates.
- [x] **2.5** `apply(state, HandDealt)` reducer + `deriveView(state, playerId)`, enough for
      2.1's `viewFor()` assertions to pass. *Done when:* 2.1 is green.
- [x] **2.6** Config validation: deck size must equal `players * handSize + blindSize`.
      *Done when:* an inconsistent `GameConfig` is rejected at construction time with a
      clear error (invalid config is a programming error — a thrown `ArgumentError` at the
      constructor is appropriate here, unlike game-state errors which are `Rejected` results).

## Epic 3 — Game state and hidden information

- [x] **3.1** `MasterGameState` — server/engine-only, full information.
- [x] **3.2** `PlayerView` — derived per player: own cards in full, others as counts,
      table cards visible, blind hidden unless rules say otherwise. *Done when:* a player's
      view never contains another player's concealed cards (assert at the type/serialization
      boundary, not just in UI).
- [x] **3.3** Pure `deriveView(master, playerId)` function. *Done when:* a mutation that
      leaks a hidden card is caught by a test.

## Epic 4 — Picking phase + all-pass resolution

- [x] **4.1** Pick/pass turn order starting left of dealer. *Done when:* the prompt advances
      correctly and stops on the first pick.

> All-pass resolution is a richer config axis than "doubles vs leaster" — known real-world
> resolutions include at least: (1) **misdeal-counts** — no score change, but the hand still
> consumes a slot in the session's fixed hand budget, next dealer deals; (2)
> **redeal-doesn't-count** — same dealer redeals, the failed deal does *not* consume a slot,
> only the eventual resolved deal does; (3) **Leaster** — the hand is played out under a
> different win condition (least points among trick-takers, or least points among all
> players including those with zero tricks), with a configurable tie-break that itself
> sometimes falls back to (1)'s behavior; (4) **dealer-must-pick** — removes the all-pass
> branch entirely by forcing a pick, regardless of hand quality; (5) **Doubles** — same as
> (2) (redeal, doesn't consume a slot), but additionally queues a forward-looking scoring
> obligation on however many *future, counted* hands it takes to spend, escalating on
> repeated all-passes. Each strategy should expose two independent properties rather than
> assume one implies the other: **does this hand consume a counted slot in the session's
> fixed hand budget**, and **what is the scoring effect** (none / Leaster settlement / queued
> future multiplier). Doubles is the only one of the five with a cross-hand carry-forward
> obligation — see 4.4.

- [x] **4.2** (Done as `AllPassRule`: `doubles` (default), `leaster` or `redeal`
      (scrap; doesn't count as a hand), with
      `isLeasterTricklessWinAllowed`; tie pays nothing. Other strategies below remain
      future options.) `AllPassResolution` strategy interface (config-selectable), each strategy
      exposing "consumes a counted hand slot?" and "scoring effect" independently, covering
      at least misdeal-counts, redeal-doesn't-count, Leaster (with a configurable tie-break),
      dealer-must-pick, and Doubles. *Done when:* each of the five behaves per the note above
      and is swappable via `GameConfig` alone.
- [x] **4.3** Escalating doubles tracker: pass again → next *two* hands doubled, and so on.
      Same dealer redeals *while the misdeal streak continues*; the moment any hand has a
      picker, dealer rotation resumes normally and the queued multiplier credit travels by
      **hand-count, not dealer identity** (confirmed design intent — a dealer is never locked
      in place to personally clear the credit backlog; see design discussion). *Done when:* a
      sequence of all-pass hands produces the documented escalation, redeal-during-streak is
      honored, and a credit queued during one dealer's deal is correctly spent on a
      later, normally-rotated dealer's hand.
- [x] **4.4** (`GameEndRule`: `endOnSchedule` default, or `playOutDoubles` — keep
      dealing until no doubles remain; a table setting in the CLI, server and web app.)
      What happens when the **last** hand of a game is passed out, and
      to doubles still queued when the game ends, must be a configurable game
      setting (decided by the maintainer), tied to the all-pass resolution of 4.2:
      some tables play a Leaster when everyone passes. Current behaviour, until it
      is configurable: the game ends on a passed-out last hand and unspent doubles
      are dropped.

## Epic 5 — Bury

- [x] **5.1** Picker takes the blind and buries `buryCount` cards (config). *Done when:*
      picker's hand returns to the correct size and buried cards leave play but are recorded
      for scoring.
- [x] **5.2** Bury legality rules. Maintainer confirmed: no restrictions beyond the J♦
      announcement (already enforced). Revisit only if another variant needs them.

## Epic 6 — Partner determination (Jack of Diamonds calling)

> A previously-undocumented core mechanic: unless the picker goes alone, their partner is
> whoever holds the J♦ — unknown to the table until revealed by play. This determines team
> membership for scoring (Epic 9) and gates whether the blind can be stolen at all (Epic 7).

- [x] **6.1** Default partnership: if the picker neither chops nor buries J♦, their partner
      is whoever holds J♦, resolved for scoring purposes (Epic 9) — not revealed to other
      players during play unless/until the card itself is played, per the hidden-information
      invariant. *Done when:* a non-chopped, non-J♦-buried hand resolves the correct partner
      at settlement time.
- [x] **6.2** "Chop" declaration: the picker may declare chop at bury time, declining the
      J♦ partnership and going alone. *Done when:* a chopped hand scores as picker-alone,
      ignoring whoever holds J♦.
- [x] **6.3** Illegal chop: a picker holding J♦ themselves may not declare chop (no partner
      exists to cut off; the announcement would mislead the table into believing one exists
      elsewhere). *Done when:* attempting to chop while holding J♦ is rejected with a typed
      reason.
- [x] **6.4** Mandatory bury announcement: burying J♦ must be announced at bury time (it
      also removes any possible partner, since the card leaves every active hand). *Done
      when:* burying J♦ without the announcement flag is rejected; with it, the bury
      succeeds and is recorded as partner-less.
- [x] **6.5** An announced J♦ bury **blocks** the steal, like a chop (revised by
      the maintainer, 2026-12-02; it was first decided the other way). The picker
      has openly gone alone. A picker who secretly *holds* the J♦ must still be
      offered the steal, or skipping it would tell the table they hold it. The table shows
      the picker as `picked (buried J♦)`, distinct from `picked (chop)`.

## Epic 7 — Steal the blind

> Offered only to players who never got a chance to pick — i.e., whoever comes after the
> picker in the pick/pass turn order (left of dealer → ... → dealer last); if the dealer
> picked, no one is offered a steal at all. Never offered if the picker declared chop
> (Epic 6.2); not offered after an announced J♦ bury either (Epic 6.5). Offered only after the bury concludes, in turn order starting left of the
> picker and ending at the dealer; default is decline (no prompt friction — skip via a
> single keypress); the first player to accept gets it and no one else is asked. A picker
> who secretly holds J♦ (and so cannot legally chop, per 6.3) has no way to block the offer
> — stealing proceeds normally in that case; this is an accepted asymmetry in the house
> rules, not a bug. Stealing = going alone; the stealer does not see the blind.

- [x] **7.1** `StealDeclaration` window: opens once the bury concludes (and only if the
      picker didn't chop), offered in turn order to eligible players only (those after the
      picker, up to and including the dealer), first acceptance wins and ends the offering;
      default is decline. *Done when:* a sequence of declines followed by one acceptance
      grants the steal to exactly that player and stops offering the rest; a chopped hand
      never opens the window at all.
- [x] **7.2** Eligibility rule: only players who never got a chance to pick (those whose
      pick/pass turn would have come after the picker) are offered a steal — players who
      already passed are not re-offered. *Done when:* if the dealer is the picker, no one
      is offered; otherwise exactly the players after the picker through the dealer are
      offered, in that order.
- [x] **7.3** Steal sets the stealer to "alone" and emits a notification event before the
      first lead. *Done when:* defenders' views show the steal before any card is played.
- [x] **7.4** Stealer never receives blind contents in their view. *Done when:* a test
      asserts the blind is absent from the stealer's `PlayerView`.
- [x] **7.5** Feature flag in config: `stealTheBlind: on/off`. *Done when:* with it off,
      the declaration option never appears.

## Epic 8 — Trick play

> This is where the transient-result-snapshot rule first bites (see `CLAUDE.md`'s
> "Result phases are transient snapshots" invariant): completing a trick emits a
> `TrickResult` snapshot and then the next `TrickPlay`/`HandResult` snapshot, with
> no acknowledge `Command` — the engine rests only at the next lead. Trick-end
> *display* pacing is the presenter's job (buffering the snapshot stream), not the
> engine's; AI never pauses. See also Epic 11 / 13.8.

- [x] **8.1** Legal-move validation: follow led suit; trump rules; using the variant's
      trump definition. *Done when:* illegal plays rejected, legal plays accepted, across
      both variants.
- [x] **8.2** Trick-winner resolution using the trump comparator + lead suit. *Done when:*
      table-driven cases pass, including 7♦ winning under spitzer order.
- [x] **8.3** Play a full hand of tricks; collect won cards per player/team. *Done when:*
      all tricks resolve and every card ends in exactly one trick pile.
- [x] **8.4** Auto-play the last trick (table setting, **on by default**). When the
      fifth trick is taken, every player has one legal card left, so the engine plays
      the sixth trick itself: the snapshot stream goes TrickResult(5) →
      TrickResult(6) → HandResult with no decision in between. *Done when:* with the
      setting on, no player is asked to act on the last trick; with it off, play is
      unchanged; the server table setting and web home screen offer it.
- [x] **8.5** Auto lay down (table setting, **on by default**). Once a trick is taken,
      if some player is *certain* to win every remaining trick, the engine plays the
      rest of the hand itself, trick by trick (each emits its TrickResult snapshot),
      and every view says "<name> will win all remaining tricks". Other cards go
      where any legal choice puts them, the human's included (the score cannot
      change: the layer-down takes every trick).
      **Certainty is judged from what that player has seen, never from the
      engine's master state.** The cards "still out" are the 26-card deck minus
      cards played so far, minus their own hand, minus the bury **only if they
      buried it** (so a defender can't lay down because the picker buried the Q♣).
      - **On lead:** every card in hand beats every card still out, whether in its
        own suit or in trump. (Winning keeps the lead, so this holds for every
        later trick.)
      - **Not on lead:** every card in hand is a trump higher than every trump still
        out, since only that wins whatever is led.
      Applies to any player: picker, partner, defender or Leaster player.
      *Done when:* table-driven cases cover:
      - on lead with a boss fail ace;
      - not on lead with that ace (no lay down);
      - a picker who buried the top trump (lay down) vs a defender with the same
        hand (no lay down);
      - the setting off.

      The server table setting and web home screen offer it. Subsumes 8.4 when both
      are on, but each is a separate setting.

## Epic 9 — Scoring (config-driven)

- [x] **9.1** Point values per card; sum tricks; include buried cards for the picker side.
      *Done when:* total points across both sides equal the deck's fixed point total.
- [x] **9.2** Determine picker side vs defenders, accounting for alone (chop), steal, and
      partner-via-J♦ (Epic 6). *Done when:* win/loss thresholds resolve correctly for
      alone, partnered, and stolen cases.
- [x] **9.3** No-trick-pick penalty: a picker (or stealer) who personally takes no trick
      pays `noTrickPenalty` (default 4) to every other player, win or lose, never doubled;
      on a stolen hand only the stealer. *Done when:* the acceptance spec "a lone picker
      swept without a trick" settles 22 / −66.
- [x] **9.4** Apply doubles (×2 on the base payout only) to the hand's settlement.
- [x] **9.5** Round of doubles: the dealer's last-dealt card (the cut) being K♦ queues 4
      doubles hands including this one; a 60/60 hand queues 4 starting with the next.
      Triggers stack on the doubles queue. Both configurable. Announced in the view
      (`isCutCardDoubles`, `queuedDoublesHands`, `isTiedHand`).
- [x] **9.6** House payout table: per defender, 2v2 — sweep 3, 91+ 2, 61–90 1, 31–60 −2,
      ≤30 −4, no trick −6 (picker and partner paid alike); alone ×3 per defender
      (`loneMultiplier`). Sweep is by tricks only. *Done when:* every row has a unit test
      and the API specs agree.

## Epic 10 — Bounded multi-hand session

> A session is bounded: a fixed number of rounds, agreed before play begins via
> `GameConfig.roundsPerGame`. A "round" is one full trip around the table — every player
> deals exactly once — so `roundsPerGame * playerCount = handsPerGame`. There is no
> separate `Game` class; `GameSession` owns all of this tracking internally.

- [x] **10.1** `GameConfig` requires `roundsPerGame`; the session derives total hands as
      `roundsPerGame * playerCount`. *Done when:* a 4-player session with
      `roundsPerGame: 20` tracks a budget of 80 hands.
- [x] **10.2** The hand budget is fixed at construction time via the immutable `GameConfig`
      — no operation extends or shortens it afterward. *Done when:* there is no API that
      mutates the session's hand count after construction.
- [x] **10.3** The session aggregates the running tally and doubles/penalty escalation state
      across its hands (carrying forward what Epic 4's escalation tracker and Epic 9's
      scoring produce, hand to hand). *Done when:* playing every hand in a session produces
      one final settlement reflecting every hand's contribution.
- [x] **10.4** The session auto-deals the next hand after each `HandResult`; once
      `handsPerGame` hands have been played it emits `GameResultPhaseView` and halts —
      no further commands are accepted. *Done when:* a session configured for N rounds
      plays exactly `N * playerCount` hands and ends.

## Epic 11 — Terminal play (MVP MILESTONE 🎯)

> Goal: sit down and play a full 4-player Spitzer `Game` in the terminal, one human + three
> AI, the way you play King 9 — including your house rules.

- [x] **11.1** Render a `PlayerView` to the terminal (hand, table, scores). *Done when:*
      a dealt hand prints legibly, cards numbered for selection (no trump grouping/sorting
      required for v1 — selection is by number, not by suit/trump knowledge).
- [x] **11.2** Prompt the human for pick/pass, bury, steal, and each card play; validate
      against engine legality. *Done when:* illegal input is re-prompted, never crashes.
- [x] **11.3** Drive a complete hand end-to-end (deal → pick → bury → [steal] → tricks →
      score) against placeholder AI. *Done when:* one full Spitzer hand plays to settlement
      in the terminal.
- [x] **11.4** Play a full session (the round count fixed in `GameConfig`) hand-by-hand in
      the terminal; the engine carries tally and doubles/penalty state internally (Epic 10)
      and emits `GameResultPhaseView` once the agreed rounds are complete.
      *Done when:* a session configured for N rounds plays to completion and the CLI reports
      the final result without the player having to decide when to stop.

**🎯 Reaching 11.4 is your first real, playable milestone.**

## Epic 12 — First AI + the benchmark harness

> The AI is an **external consumer** of the engine's command/query contract — the same one
> a human-driven CLI uses — not an engine internal. It reads a `PlayerView` and submits the
> same commands (pick/pass, bury, steal, play) a human would, with no privileged access to
> engine internals. This is what makes "every seat is an AI" trivial for large-scale
> rule-impact experiments.

- [x] **12.1** `SheepheadAi` interface: `decidePick`, `decideBury`, `decidePlay`,
      (later) `declareSteal`. Separate decision trees for picker-role vs defender-role.
      *Done when:* the terminal game runs with an AI implementing the interface.
- [x] **12.2** `RandomAi` — 50/50 legal choices. *Done when:* it can fill all three
      opponent seats and complete hands.
- [x] **12.3** Headless simulation runner: construct N `GameSession`s among given AIs with a
      seeded RNG, collect win rates. *Done when:* 4× `RandomAi` over a large N converges to
      near-equal win rates (your control baseline), and the runner can compare two
      `GameConfig` variants (e.g., a rule toggled on vs off) over large N to measure the
      rule's impact.
- [x] **12.4** First rules-based decision (e.g., "Keep Stopper" for defenders) behind the
      `SheepheadAi` interface, with an `explain()` hint string. *Done when:* the rules AI
      beats the random baseline by a statistically clear margin in the sim, AND the same
      rule object can emit a coaching hint in the terminal.
- [x] **12.5** Principled AI ("v6"), now what `AiKind.rules` builds: the default
      opponent, every server computer seat, and the hint advisor. Found by simulation
      (see `AI_PRINCIPLES.md`): a Monte Carlo look-ahead player was the teacher, and
      each principle was kept only if it won seeded duels. Pick: the beginner-guide
      patterns weighed by seat, plus later seats pick lighter, and a J♦ hand (forced
      alone) needs strength 11 (dealer 9). Bury and chop: the guide's (fewest fail suits,
      most points; chop on 4 sure tricks or strength 12). Play: an ordered list of
      principles over everything the player knows (every card played, friends and foes,
      outstanding and boss trump, suits led, the picker's voids), each explaining itself.
      Results (12k games): +11.5 points a game against 3× the guide AI, +180 against 3×
      random, level with look-ahead (−0.4).
- [x] **12.6** Make the better AI the default (done by 12.5).
- [ ] **12.7** A stronger teacher to find the next principles: look-ahead for picking and
      burying too, more imagined deals, beliefs for signalling/deception; or train a bot
      on seeded self-play (maintainer, 2026-11-27). Re-check v6 against human games.

## Epic 13 — Terminal CLI experience details

> Captured from CLI-design discussion, ahead of full implementation in Epic 11.

- [x] **13.1** Session config is hardcoded for v1 (a single `GameConfig`, fixed round
      count) — no file loading yet. *Done when:* the CLI constructs a `GameSession` with no
      user-supplied configuration at all.
- [ ] **13.2** *(deferred, not v1)* Load `GameConfig` from a JSON/YAML file, selectable via
      a CLI flag, so more than one config can be used. Parked until after the MVP milestone.
- [x] **13.3** Launch goes straight into hand one — no menu/lobby screen.
- [x] **13.4** Card selection by number: the hand is listed with each card numbered; the
      human types a number to play a card, or comma-separated numbers to bury multiple.
      *Done when:* selection works without needing sorted/grouped trump display.
- [x] **13.5** Illegal selections are rejected with a re-prompt and explanation, rather
      than filtering the displayed list down to only-legal cards. *Done when:* an illegal
      pick shows the rejection reason and re-prompts against the same full hand listing.
- [x] **13.6** No coaching/hints in the CLI MVP. Parked for later, alongside Epic 12.4's
      `explain()` hint string.
- [x] **13.7** End-of-hand screen shows both this hand's point swing and the cumulative
      running tally across the session. Settlement is zero-sum across players.
- [x] **13.8** After each trick completes, hold the screen showing all four played
      cards and who won, waiting for the human to press Enter before advancing to the
      next lead. The engine has already moved on — this is a display pause in the UI,
      not an engine pause. AI players do not pause. *Done when:* the trick result is
      visible after every trick and input is required before the next lead prompt
      appears.
- [x] **13.9** Advance to the next hand via Enter after the settlement screen (not
      literal spacebar/raw-mode input, to avoid needing raw terminal mode in Dart).
      *Done when:* pressing Enter after a settlement screen starts the next hand.
- [x] **13.10** When the session completes (Epic 10.4), the CLI prints the final settlement
      and exits — no offer to start a new session automatically.

---

## Epic R — A robust, teachable AI (decided 2026-12-08)

> Goal: an AI that is strong against people, not just against copies of
> itself, and whose every gain is a rule a player can learn. Every change
> is measured as a duplicate-deal duel with a confidence interval, against
> a panel of opponent types, and recorded in `AI_PRINCIPLES.md` (kept and
> rejected alike, with their intervals). No self-play RL or search-based
> play: strong but unexplainable, and prone to private signals.

- [x] **R.1** *Duplicate duels with confidence intervals.*
      `tool/ml/duplicate.dart` + `duel.sh`: each deal played with the
      candidate and the control in all four seats; mean ± 95% interval per
      opponent type. *Done:* an identical candidate scores exactly 0.
- [x] **R.2** *Robustness panel.* Opponent types `cur` (shipped AI),
      `cur+noisy` (15% random cards), `beginner` (simple habits, reads
      nothing), `cur@70` (over-reader), `v7:…` (older version); `cur-take`,
      `cur-keep`, `cur-bank` switch off each recent change.
- [x] **R.3** *Re-check v12–v14 on the panel* (2026-12-08, duplicate
      duels with 95% intervals). Taking a trick (+0.02 to +0.12) and banking
      points (+0.06 to +0.63) gain against every opponent. Hiding the J♦
      lost to beginners (−0.47) and v7 (−0.30); narrowed to equal cards it
      gains +0.30 to +0.41 against readers and loses to no one.
- [ ] **R.4** *A frozen benchmark:* fixed deal seeds and fixed opponent
      bots that never change as the AI improves, run on every new version
      to show progress over time.
- [ ] **R.5** *A partner belief model:* refit the partner reader's
      evidence weights to simulated hands where the truth is known, kept as
      simple weights so it still explains itself (better "Partner?" dial
      and hints). Include smaller schmears, e.g. a king thrown on the
      picker's trick (feedback 2026-12-07). Later: who holds which unseen
      trump.
- [ ] **R.6** *More from the points read:* give up the pointless 7♦ late
      when points decide the hand; a lone picker leading the A♦ vs the 7♦
      (triage 2026-12-07). Already tried: win the trick that crosses a
      line (lost).
- [ ] **R.7** *Mixed tables:* duels with uneven opponents (e.g. two
      careless players and one good one), as at a family table.
- [ ] **R.8** *Learn people's habits from archived games:* pick rates,
      leads, schmears; model the beginner opponent on them, and find hands
      where people beat the AI seats or ignored a hint and did better.
- [x] **R.10** *Notice a timid table* (v21, 2026-12-30): after two signs that the
      others pass good hands, the AI and the hints pick by the timid-table
      targets. See `AI_PRINCIPLES.md`, "Noticing a timid table".
- [x] **R.13** *Defenders work together* (v24, 2026-12-31): from Jesse's
      "the AI is selfish". A defender keeps their queens and 7♦ off a trick
      the side already has, gives points to a friend winning with a queen or
      better, and doesn't lead an ace into a picker who plays last. Giving a
      play to a whole side at once gains no more than one player at a time.
- [x] **R.12** *Bury the richest low trump* (v23, 2026-12-31): from a hint the
      maintainer questioned; the AI, hints and lessons share it. See
      `AI_PRINCIPLES.md`, "Bury the richest low trump".
- [ ] **R.9** *Triage after every version:* regenerate the review
      scenarios, run `tool/ml/triage.dart` over the flags, sort noise from
      patterns, duel the patterns.
- [x] **R.10** *(answered by v24, R.13)* *Check feedback 2026-12-07 #4:* does a defender overtake a
      winning friend against a lone picker with no enemy behind?
- [ ] **R.11** *Invariant fuzzing:* millions of random games asserting
      every hand's points sum to 120, every play is legal, scores balance.
      Check what the engine tests already cover first.

## Epic S — Online play (engine behind an HTTP + WebSocket API)

> Milestone: friends play together from their own machines; empty seats can be
> filled by an AI. The outer loop is a suite of **end-to-end acceptance specs that
> drive the real server over real HTTP and WebSocket connections**. In those specs the
> test suite itself plays every seat — four connections, each a player it fully
> controls — so every hand is scripted (stated deal + stated actions) and nothing
> depends on AI judgement. AI seats appear only in specs about AI seat-filling.
> Most specs start the server in-process on port 0; a few smoke specs launch the
> real `bin/server.dart` as a separate process. Deal/seed hooks are accepted only
> when the server runs in test mode. No sleeps: the driver waits for a matching
> view, with a timeout that reports the last view seen.

- [x] **S.1** `packages/sheephead_acceptance` (specs / DSL / server driver), wired into
      `tool/test_all.sh` and CI. *Done when:* the walking-skeleton spec runs and fails
      for want of a server.
- [x] **S.2** Wire format (`packages/sheephead_protocol`): lossless JSON for commands,
      results and player views. *Done when:* every boundary type round-trips in tests,
      and malformed input decodes to an error, never a crash.
- [x] **S.3** Walking skeleton: create a table over HTTP, four players join, connect by
      WebSocket and play one full hand to its result. *Done when:* the spec passes.
- [x] **S.4** Hidden information on the wire: no message sent to a player carries
      another player's concealed cards, the blind or the bury.
- [x] **S.5** Rejections go back to the player who sent the command, and only them.
- [x] **S.6** Every player receives every snapshot, in order, including result frames.
- [x] **S.7** AI seat-filling: a table can be created with AI seats, which act on their
      own and never pause.
- [x] **S.8** Robustness: unknown table code, full table, bad token, malformed JSON
      all get clean errors; tables are isolated from each other.
- [x] **S.9** Process smoke spec: the real `bin/server.dart` starts, binds a port and
      plays a hand. Test hooks are refused when not in test mode.
- [x] **S.10** CLI remote client: the presenter talks to an `IGameClient` (async
      `submit`), with a local and a remote (WebSocket) implementation; flags `--server`,
      `--join`, `--name`, `--ai`. *Done when:* two terminals play a game.
- [x] **S.11** Deploy the server where friends can reach it: https://api.sheephead.club
      (Fly.io; `tool/check_image.sh` plays a hand against the image before deploy).
- [x] **S.12** Reconnect: a dropped player reconnects to their seat with its token and
      sees the game as it stands; a new connection replaces the old one; the CLI
      retries by itself and rerunning `--join` takes back the same seat.
- [x] **S.13** Server hygiene: tables idle for 6 hours are forgotten; at most 1000
      tables; CORS open to any origin (no cookies, seats need their token).
- [x] **S.14** Persist tables so a deploy or restart doesn't end games in progress:
      each table's request (with its seed), seats and accepted commands are saved as
      JSON (`--data-dir`, a Fly volume at `/data`) and replayed on start.
- [x] **S.16** Stalled tables: every view says whose turn it is; the server pushes the
      seat list (who is connected); clients show "Waiting for …"; any seated player can
      put a computer player into an empty or disconnected seat (`/ai <seat>` in the
      terminal, a button in the web app). Saved, so it survives restarts.
- [ ] **S.15** Accounts and named, persistent players.

## Epic W — Web app (Flutter, sheephead.club)

- [x] **W.1** Offline play against the rules AI, entirely in the browser.
- [x] **W.2** Online: open a table (with 0–3 AIs) or join by code; seat remembered in
      the browser; reconnects by itself.
- [x] **W.3** Same pacing as the terminal (result frames held until Continue), legal
      cards highlighted, bury by tapping two cards, hints.
- [x] **W.4** Deployed at play.sheephead.club (moving: Epic V).
- [x] **W.5** Polish: card faces (corner indices, centre pip, gold edge on trump),
      played cards animate in, your own card shown on the table, the hand fits a phone
      screen, trick history sheet (history button).
- [ ] **W.6** Further polish: sound, deal/collect animations, real card art.
- [x] **W.7** Following suit is the player's job: every card in the hand looks playable.
      One that isn't shakes and stays, with a one-line reason ("Q♥ is trump. You still
      have a heart."); after a second wrong try the playable cards are lifted. Nobody
      else sees it and it costs nothing. "Dim cards I can't play" (help settings, off by
      default) brings back the dimming. The gold star on trump shows only with the card
      guide on.


## Epic V — Moving to sheephead.club

The game replaces the "Coming Soon" page. Both addresses serve the same build.

- [x] **V.1** *Handover.* `play.sheephead.club` passes what the browser keeps (stars,
      settings, seats, sign-in) to the new address in the link's fragment, which never
      reaches a server, then forwards; `?t=`, `?h=` and `?signIn=` carry on. Moves in
      once; stars at both are merged. Off until built with
      `--dart-define=NEW_HOME=https://sheephead.club`.
- [ ] **V.2** About page: "Get Notified", "Message Me" and "Buy Me A Burger".
- [ ] **V.3** *Host on Cloudflare,* because Netlify's badge can't be turned off. Done
      2026-12-28: the domain's DNS and the game at sheephead.club. Left: `play` and `www`
      (`DEPLOY.md`, from 2026-12-30). Then drop `netlify.toml`, the badge styling in
      `index.html` and `badgeStrip`.
- [ ] **V.4** The new address in the handover (`deploy_web.sh`), sign-in emails, shared
      results and the docs. Written; goes live with `play` in V.3.


## Epic N — On the phone's home screen

Decided 2026-12-27: no App Store or Play Store. Players save a shortcut to the web app.

- [x] **N.1** The shortcut has the game's own name and icon (Q♣) and opens full screen.
- [x] **N.2** It opens with no connection, so playing the computer and training work
      offline. It must be opened once with a connection first; with one, the newest
      version is always used.
- [x] **N.3** A short "Add to Home Screen" tip for phone players in a browser, on the first
      screen until "Got it". Not shown at `play.sheephead.club`, the address being left.
- [x] **N.4** Signing in from the shortcut. An iPhone keeps the shortcut's storage apart
      from Safari's and opens the emailed link in the browser, so the sign-in box takes
      a pasted link. Opening a link asks before using it, so a preview, an email scanner
      or the wrong browser no longer spends it. Still by link only, no code to type.
      Live and checked on an iPhone 2026-12-29.
- [x] **N.5** Opened from an iPhone's home screen, the app starts 20 points lower, clear
      of the phone's blur under the status bar. To check on an iPhone after deploy.


## Epic T — Around the table: sitting out, watching, teaching, pacing

> Build order: T.4 observers first. Its "sees everything" view is reused by T.2 and T.3.

- [x] **T.1** *Dealer sits* (5 seated players). The dealer deals to the other four and sits
      the hand out. A round is every seated player dealing once, so 5 hands with 5
      players. The sitting dealer scores 0 that hand: payouts are only among the four who played. Play order starts left of
      the dealer and skips them. The player on the dealer's right picks last, and the
      steal ends with them. The K♦ cut card is the last card dealt overall (to the
      player on the dealer's right). A round of doubles is 5 hands: one per seat.
- [x] **T.2** The sitting dealer sees everything: every hand, the blind and the bury.
- [x] **T.3** *Face-up mode* (table setting, for teaching). Every hand is shown to
      everyone, so the table can talk through each choice. The blind and bury are
      face up too, as an observer sees them.
- [x] **T.4** *Observers* (table setting: allow observers). A non-player joins to watch
      and sees everything, as the sitting dealer does. Every player is shown
      "Janice is observing" for as long as they're there.
- [x] **T.5** *"Play for me until I'm back"*: a player hands their seat to the AI and takes
      it back whenever they like. The table can see that the seat is on autopilot.
- [x] **T.6** *Turn timer* (table setting). Each decision has a countdown (15 s). One tap
      on "More time" extends it (to 60 s). At zero the AI acts for the player. It covers every
      decision: pick/pass, bury, steal and card play.
- [x] **T.H1** *Ask if I stray from the hint* (2026-12-30): a player's own setting, off
      by default. A move the hint would not make asks "Are you sure?" without
      showing the hint. Never where hints are not allowed; an equal card never asks.
- [x] **T.H2** *Think harder* (2026-12-30): a button beside a card-play hint plays the
      hand out up to 100 ways in at most 5 seconds and says which card came out best, or
      that it is a close call. Wherever hints are allowed; card play only, not picking,
      burying or stealing. With 40 imagined deals it beat v22 by 5.7 ±1.7 a game over
      630 games against three v22 (it imagines opponents who play as v22 does, so expect
      less against people). In a browser engine on a laptop 100 deals took a median of
      1.2 s on the first trick; phones not measured.
- [ ] **T.H3** *Card play from player reports* (v22, built; awaiting the maintainer's decision,
      as it loses 0.10 ±0.05 to beginners and gains 0.11 ±0.08 on v21):
      schmearing by the maintainer's rules, checked by `schmear_conduct.test.dart`; a secretly lone picker opens with another
      jack, not the J♦. See `AI_PRINCIPLES.md`. After the deploy, the daily days and
      review scenarios must be made again as v22.

## Epic L — Learning from real players

> Decided 2026-12-02: real players are the main source of truth for the AI
> and the teaching. Some players are widely regarded as great in real life;
> their games matter most, so player identity is kept (pseudonymously), not
> stripped.

- [x] **L.1** *Feedback with the game attached.* "Send feedback" in the table
      menu: tags, a comment, and the game as the player saw it (view, the latest
      60 snapshots, settings, app version). Kept on the server
      (`POST /feedback`); the maintainer reads them with `ADMIN_TOKEN`.
- [x] **L.1b** *Reports people remember to send* (2026-12-30): "Report this hand"
      beside "Next hand" when a hand is over; the form opens by saying we will
      see the hand as they did. In the table menu it is "Report a problem or idea".
- [x] **L.1c** *Review a finished hand* (2026-12-31): "Review hand" beside
      "Next hand", and "Review the last hand" in the table menu, in every kind
      of game (casual, online, daily, ranked, tournament; the maintainer
      decided against locking tournament hands). It opens at the deal, every
      card face up, and steps back and forward through every decision with
      the rules AI's choice and reasons. "Comment" sends the whole hand, the
      step and what the AI said. The engine records hands as they are played
      (`RecordingSession`, `HandReviewer`); a server table keeps its last 3
      (`GET /tables/{code}/hands/{deal}/review`).
- [ ] **L.1d** Review older hands too: past daily and tournament hands from
      their history, and hands watched as an observer.
- [ ] **L.1e** *Experts against a chopping AI:* three people defend 40 chosen
      deals where the AI's hand only just meets its chop standard; the AI
      defends the same deals for comparison, and where they differ the expert
      says why.
- [ ] **L.2** Feedback adds a screenshot, and the full game record (seed and
      commands) so a report replays to its exact moment.
- [x] **L.3** *Archive finished online games* instead of discarding the
      journal: settings, seed, seat names (never tokens), every move by
      everyone (people, computer players, autopilot) and the final standings;
      an abandoned table is archived unfinished when dropped. The moves replay
      the game exactly from the seed (checked by `game_archive.test.dart`).
      Kept in `/data/games`; the maintainer reads them with `GET /games`.
- [ ] **L.4** *Offline games too*, uploaded when finished, after asking the
      player once ("Help improve the computer player?").
- [ ] **L.5** *Player identity:* a stable random player ID per device, with the
      name played under, so a player's games link together. Players are told
      games are recorded with their player name.
- [ ] **L.6** *Notable players:* a list the maintainer curates of players known
      to be great; analysis can filter and weight by them.
- [ ] **L.7** Per-decision context: think time, hints asked and followed,
      autopilot.
- [ ] **L.8** *Analysis tools:* replay the archive into one row per decision
      (the situation, the human choice, the rules AI's and Strongest's choices,
      look-ahead values); disagreement studies on human play.
- [ ] **L.9** Imitation learning from human (and notable players') games.

## Epic M — The daily match

> Decided 2026-12-03: a Wordle-style daily match. Everyone plays the same
> seeded hands against the same computer opponents, once, helpers off, and
> sees how they did against the AI and the best possible score. The days are
> chosen on the maintainer's machine and uploaded. Players who beat the AI
> again and again are how the AI and the teaching keep learning.

Settled by the oracle study (`AI_PRINCIPLES.md`, "daily-match oracle"): only
the player's own decisions branch against a deterministic AI, so every line
through a hand can be tried (about a second a hand). Each hand stands alone
(its own seed, no doubles carried) so a day's best is the sum of its hands'.

Decided 2026-12-03: **4 hands a day**, one per seat. A hand everyone passes is
thrown out and the same dealer redeals: no doubles, not counted
(`AllPassRule.redeal`). The day file's format lives in `sheephead_protocol`,
which the sim may now use.

- [x] **M.1** *Choosing a day, locally.* `dart run bin/daily.dart <date>
      <first seed> <count>` (in `sheephead_sim`) screens candidate seeds with
      `HandOracle` and prints a **day file** (`DailyDayDto`, in protocol):
      for each seat the hand where decisions matter most, (best − AI) +
      (best − random), with the best possible, the AI's and a random
      player's score.
- [x] **M.2** *Upload and serve a day.* The maintainer uploads day files to
      the server (`ADMIN_TOKEN`); the server serves today's day.
- [ ] **M.3** *Logged in.* The daily match needs an account (builds on L.5
      player identity). Sign in by **email magic link**: the player gives an
      email, the server mails a one-time link (short-lived, single use), and
      following it gives a session token. No passwords. An account is its
      email; the mail service sits behind an interface, faked in specs.
      Server side done (`/login`, `/login/verify`, `/me`; Resend via
      `RESEND_API_KEY`, `MAIL_FROM`, `SIGN_IN_LINK`). Left: the web app's
      sign-in screen and following `?signIn=<code>`.
- [x] **M.4** *Play it.* The day is played on the server, so it can't be
      retried: one try per account per day, against the AI, helpers off.
      Decided: a private server table (today's seeds, `dailyConfig`, the AI
      in the other seats); a player who leaves can come back and finish,
      even after midnight; their own animation pace applies and can be
      changed; no turn timer.
- [x] **M.5** *How did I do.* A results bar, random ← you → AI → best, and the
      player's rank among everyone who played the day.
- [ ] **M.6** *My costly moments.* For each decision that left the AI's line
      and cost a lot: the hindsight swap ("doing what the AI did here would
      have scored X"), checked by look-ahead from what the player could see,
      so only real mistakes are taught ("unlucky" otherwise); each links to
      its principle.
      Shipped first (2026-12-03): the hindsight swap, costly = 2+ points,
      at most 3 per hand, labelled "In hindsight", shown under each hand's
      bar (engine `HindsightCoach`). Left: the look-ahead fairness check.
- [x] **M.7** A share grid with no spoilers (a square per hand), and streaks.
      Chosen while the maintainer was away (2026-12-03; easy to change):
      squares ⭐ matched the best, 🟩 at least the AI, 🟨 above random,
      🟥 not; the text is the date, the squares, total · place · 🔥streak
      (past one day), and sheephead.club, copied by a Share button. A
      streak is days in a row with every hand finished, alive through
      today until today ends.
- [ ] **M.9** *A daily puzzle, not an exam* (from the first playtest,
      2026-12-03: the day felt like an intense test, and comparing against a
      hindsight-perfect line made matching the AI feel like failing). Who it
      is for: the learner, the daily-habit player and the rusty player
      first; the show-off second.
      Done: the **novice** (`AiKind.novice`: the rules AI with a quarter of
      its picks and cards random; it never chops or steals at random) is
      the yardstick instead of random; no "best" marker; each hand says
      "You beat the AI by n!" / "You matched the AI" / "n behind the AI";
      at most one "Something to try" tip per hand; the place only on "See
      how others did"; share squares ⭐ beat the AI, 🟩 matched it, 🟨 beat
      the novice, 🟥 not.
      **Choosing hands** (decided 2026-12-03): a good hand separates skill
      from luck: across players of different strengths, better play
      scores better. We claim only that, never that our AI's every move is
      right. The skill gap is the weaker of the rules and strongest AIs'
      scores minus the novices' average (30 seeded novices); a hand is
      worth playing at a gap of 2+ that is also at least half the novices'
      spread (else it is luck); the biggest gap wins. A losing hand is
      welcome: holding a hand to one trick instead of a sweep is skill. A
      day has at least one losing and one winning hand when any are worth
      playing. No hindsight search, so 1,000 seeds take ~30 s.
      Done: "Practise with helps" under each finished hand opens it
      offline (the same deal and seat, the AI seeded as on the server, all
      helps on); a hand's result names its seed and seat. Without helps,
      the J♦ token does not stay beside a revealed partner (players watch
      for it, as at a real table; asked for by our main tester).
      Left: offer the practice straight from the daily table's end-of-hand
      screen, not only back on the home card.
      Later: a look-ahead player as a third strong player (with M.6), and
      novices whose blunders are human-like.
- [x] **M.10** *Names and today's leaderboard* (2026-12-03). A player
      chooses any name they like (2–20 characters, trimmed, not unique),
      asked right after their first sign-in and changed from the account
      menu (`POST /me/name`; `/me` returns it). Today's leaderboard
      (`GET /daily/leaderboard`) opens from "See how others did", only
      once the player has finished the day: place, name, the day's squares
      and total, the top ten and the player with their neighbours, ties
      sharing a place. Emails never leave the server; a player with no
      name is "A player".
- [ ] **M.8** *Learning from the players who beat the AI.* Every daily decision
      is kept with what the AI would have done. Players who beat the AI
      repeatedly, and where they left its line and gained, are reported to
      the maintainer; repeated patterns become duel candidates (feeds L.8).
- [x] **M.11** *My results over the days* (2026-12-17). Decided: a player is
      ranked by **points against the AI** (their points less what the AI
      scored with the same cards from the same seat), not raw points, so
      card luck mostly cancels. `GET /daily/history` lists every day the
      player finished, newest first (an unfinished day is left out), with
      days played, the average against the AI, the streak and the best
      streak. "My results ›" on the daily card opens a screen: the average
      ("+1.4 vs the AI"), a bar a day (green ahead, red behind), and the
      days. Specs set the server's day through `startServer(clock:)`.
- [x] **M.12** *Weekly and all-time leaderboards* (2026-12-18), by average
      points against the AI over finished days: this week (Monday to
      Sunday, US Central; 3 days to be placed) and all time (5 days).
      `GET /daily/standings?period=week|all`; names, never emails; the top
      ten and the player with their neighbours, ties sharing a place. "My
      results" switches between Me, This week and All time.


## Epic K — Ranked play (decided 2026-12-18)

> Ranked games beyond the daily four, against the bots, on the server. A
> player is rated by **points against the AI**: their points on a hand less
> what the AI scores from the same seat with the same cards and the same
> opponents, so card luck mostly cancels. The daily match's hands need the
> expensive oracle; scoring against the AI does not, so ranked hands only
> need screening for skill, not solving. Casual play (offline, helps on)
> counts for nothing.

- [x] **K.1** *How long is a fair match?* (2026-12-18,
      `sheephead_sim/tool/ml/ranked_variance.dart`: 20,000 one-hand deals
      a player, one seat against three of the current AI, then the AI in
      that seat.) Per hand, points against the AI:

      | Player | mean | spread (sd) | hands like the AI's |
      |---|---|---|---|
      | AI with 15% random cards | −0.17 | 2.6 | 91% |
      | Novice (25% random) | −0.70 | 5.3 | 80% |
      | Beginner (reads nothing) | −0.95 | 5.3 | 65% |

      Raw points spread 6.4–7.1 a hand, so scoring against the AI needs
      1.6× (weak players) to 6× (near the AI) fewer hands. A rating within
      ±0.5 a hand (95%) takes ~250–430 hands; telling a beginner from the
      AI ~120, a novice ~220, a near-AI player ~900. One 20-hand match is
      mostly noise (±2.3): **a match of 20 hands, rated over the last 20
      matches (400 hands)**, as first planned.
- [ ] **K.2** *A pool of ranked hands.* Hands screened offline for skill
      (the daily match's skill-gap screen, without the oracle), uploaded in
      batches by the maintainer. Everyone draws from the same ordered pool
      and never meets a hand twice, so same-deal comparisons (bridge-style
      matchpoints) are possible later.
- [x] **K.3** *A ranked match.* (2026-12-18) A private server table, bots
      in the other seats, helps, odds and face-up off, no undo; 20 hands
      (from K.1), the seat moving each hand. Each hand is scored against
      the AI by replaying it with the AI in the player's seat. Signed-in
      players open it from "Ranked match" on the home screen.
- [x] **K.4** *Leaving a ranked match.* (2026-12-18) A player away for 2
      minutes, or who hands their seat to the computer, has left: the AI
      finishes the hand and it counts, less 3 against the AI, marked
      "left". Coming back within the grace keeps the seat.
- [x] **K.5** *A rating.* (2026-12-18) Average points against the AI a
      hand over the last 400 ranked hands, "provisional" under 100, shown
      on the match screen. Standings ›: this week (average over the
      week's hands, 20 to be placed) and all time (the rating, once
      settled); top ten plus me with neighbours, ties share a place.
      Tier names (Lamb → … → Grand Shepherd) only later, cut from the real
      spread of ratings.
- [x] **K.6** *Tournament mode,* modelled on the Gaylord, MN tournament
      (2026-12-18): 20 rounds (80 hands), the same deals in the same seats
      for everyone, ranked by raw points; those who played every hand
      first. Save and resume until the deadline. The maintainer creates
      one (the server deals it):
      `curl -X POST "$SERVER/tournaments?token=$ADMIN" -d
      '{"id":"2027-01","name":"January tournament",
      "startsAt":"2027-01-09T00:00:00Z","endsAt":"2027-02-01T00:00:00Z"}'`.
      Players open "Tournament" on the home screen (signed in).
      *Our AIs' entries* (2026-12-31): the standings always show "Our AI" and
      "Our strongest AI", which play all 80 hands from the players' seats
      (`TournamentAi`). Their scores are worked out once and kept, so a later
      AI does not change them.

- [ ] **K.7** *Human ranked match* (decided 2026-12-19): a separate
      ranking for play against people only. Exactly 80 hands, 4- or
      5-handed (dealer sits), **no bots in any seat**, helps, odds and
      face-up off, no undo; save and resume between sittings.
  - [x] **K.7a** *Opening one by link* (2026-12-19). A signed-in player
        opens a human ranked table (4 or 5 seats) from "Ranked vs people"
        and shares its link (`?h=<code>`); it starts only once every seat
        holds a signed-in person, never a bot. `POST /human-ranked/open
        {session, seats}` and `/human-ranked/join {session, code}`; a
        player joining again gets their own seat back. The table refuses
        a computer seat, autopilot, the ordinary `?t=` join, and any move
        while a seat is open.
  - [x] **K.7b** *Playing it out* (2026-12-19). 80 hands, then the
        game's own final standings. A player stops and comes back:
        `GET /human-ranked/current?session=` names their unfinished match,
        and "Ranked vs people" offers "Continue my match".
  - [x] **K.7c** *Leaving and pausing* (2026-12-19; decided: pause
        between hands, end only if someone leaves mid-hand). Between
        hands (before any move in the hand) a player who is away pauses
        the match: nobody can move until everyone is back, however long
        that takes, so a group can stop for the day. Mid-hand, a player
        disconnected for the grace (2 minutes, as in K.4) ends the match
        where it stands: no more moves, it is nobody's current match, and
        it stays ended after a restart. Everyone at the table is told (an
        `ended` message; the banner reads "A player left or ran out of
        time, so this match has ended."). A player still waiting for
        friends to join may close the page. Each decision gets 90 seconds
        ("More time" adds 60 once); a player who lets it run out ends the
        match, placed last, the same as leaving. The clock stops while the
        match is paused.
  - [x] **K.7d** *A human rating* (2026-12-19). Each finished or ended
        match moves every player's rating Elo-style (K 32, shared over the
        pairs at the table, from 1500) by their place: by points, ties
        sharing, a player who left last. Provisional under 5 matches.
        `GET /human-ranked/standings?session=` (top ten plus me with
        neighbours); "Standings ›" in the "Ranked vs people" menu.

## Epic H — Players help train the AI

> Decided 2026-12-03: our AI sometimes comes out well behind on a hand, and
> a human can often tell whether it made a mistake or was just unlucky.
> Signed-in players review those moments, one decision each, and say which
> and why; their answers become duel candidates (as the oracle's leads did,
> see `AI_PRINCIPLES.md`). We never tell a player they were "right": we
> can't know, and the point is their judgement.

**A scenario** is one decision by the rules AI in a stand-alone hand (the
daily match's rules: `GameConfig.daily()`, the AI in every seat seeded
`seed + seat`) where changing **only that decision**, the AI playing on
as before, scores clearly better on that deal. The difference is the
scenario's **impact**. Swapping one decision, not searching every line,
throws out most hindsight: a line that wins only by also "knowing" the
rest of the hand is not a scenario. What remains is for people to judge:
was the better choice knowable, or luck?

**The rule that matters most:** the reviewer sees everything the AI's
seat knew at that moment and nothing it didn't: who dealt, who passed (in
order), who picked, any steal, a chop or announced J♦ bury, their own
bury, every earlier trick (who led, the lead card, every card, who took
it), the trick so far. So the scenario is replayed on the real engine and
shown through that seat's own `PlayerView` on the normal table screen:
nothing hidden can leak, nothing known can be left out.

**The flow:**
1. *Watch*: the hand plays out from the seat's chair at the reviewer's own
   pace (the table's pacing settings); nothing is clickable.
2. *Decide*: at the decision, the reviewer makes it, as in a game.
3. *The AI's choice*: "Our AI played the 9♦" (what, not how it turned
   out). If the reviewer chose the same, "Agree with the AI?".
4. *Opinion*: "Just luck", "The AI was wrong" or "Not sure", and an
   optional sentence.
5. *Submit*, then the impact: "On this deal, that decision made an
   18-point difference."
6. *Next scenario.*

- [x] **H.1** *Finding scenarios, locally.* `dart run bin/scenarios.dart
      <first seed> <count>` (in `sheephead_sim`) replays each seed from
      seat `seed % 4` with the AI, tries every other option at each of the
      seat's decisions (the AI playing on), and prints a **scenario file**
      (format in `sheephead_protocol`): for each seed whose best single
      swap gains at least 10 points, the seed, seat, which decision, the
      AI's choice, the better choice and the impact. The engine's replay
      lists each decision's legal options for this.
      First run (2026-12-03, v9.1): 247 scenarios in 3,000 seeds (8%),
      median impact 16; pass 87, bury 65, card 59, pick 28, steal 8.
      **Look-ahead's second opinion** (decided 2026-12-03, option C): the
      brute force knows the hidden cards; look-ahead plays from what the
      seat saw, so it is the fair judge. `tool/ml/judge.dart` values each
      card scenario's choices over deals sampled from the seat's view: of
      the first 59, the better card was better on average in 14, the AI's
      in 21, too close in 24: most swaps are luck. The review file holds
      every scenario look-ahead calls a mistake, plus one luck-or-close
      control per two, mixed in; each carries its `lookAhead` verdict, kept
      with every answer. Look-ahead can't yet judge picks, buries or
      steals, so those wait.
- [x] **H.2** *Serving scenarios.* The maintainer uploads scenario files
      (`ADMIN_TOKEN`). A signed-in player asks for their next scenario and
      is never given one they have answered; answers are stored with the
      player's account: the scenario, their choice, their opinion and
      their sentence. The server returns the impact only with the answer.
      Done: `POST /scenarios?token=`, `GET /scenarios/next?session=` (the
      least-answered first), `POST /scenarios/answer`.
- [x] **H.3** *Offered after the daily match.* Once the day is finished:
      "Help train our AI: review a few hands where it came out behind."
- [x] **H.4** *The review screen.* The flow above, offline on the device:
      the seat played by the AI up to the decision, then the reviewer.
      Done: `ReviewGameClient` plays the seat to the decision and catches
      the reviewer's choice; the table is in review mode (no hint or
      autopilot, which would give the AI away; trick history on; the
      steal always offered). A one-time explainer opens the first hand.
      Left: no acceptance spec yet (sheephead_acceptance).
- [x] **H.7** *Thinking again* (tester's ask, 2026-12-04). "Your answers"
      on the daily card lists a player's reviewed hands, newest first; tap
      one to watch it again and answer anew, starting from the last opinion
      and note. Every answer is kept; a later one carries `revision` ≥ 1, so
      the latest per player and scenario is their considered view
      (`GET /scenarios/mine`).
- [ ] **H.5** *Answers back to the maintainer.* Raw export done
      (`GET /scenarios/answers?token=`). Left: a summary by scenario: choices, opinions, sentences, counts. Scenarios where
      most say "the AI was wrong" with a shared reason become duel
      candidates.
- [ ] **H.6** Later: after answering, show how others answered ("68% said
      the AI was wrong"); tell players when a rule they found ships.

## Epic C — Training path (a skill tree that teaches the game)

> Decided 2026-12-05: a gamified skill tree takes a beginner from nothing to
> their first real game, then branches into strategy. Each node is a short
> drill with up to 3 stars: ⭐ finish, ⭐⭐ no mistakes, ⭐⭐⭐ no mistakes
> within the time limit (the timer starts on the first answer). **2 stars
> unlock the next node**, so the timer never stops a slow learner; 3 stars
> are the mastery badge. Progress is kept on the device, as settings are.
>
> Every drill deals from the table's `GameConfig` deck (26 cards by default)
> and grades with the engine's own trump, strength, legal-play and
> trick-winner logic, so a lesson can never disagree with the game. The
> question generators and graders are pure Dart (no Flutter), tested like
> the engine; the app only draws them.
>
> **Honest-question rule (enforced by the generator, not by authors):** a
> "which card is stronger" question is only asked when the answer does not
> depend on the lead: trump vs trump, trump vs fail, or fail vs fail of the
> *same* suit. Never A♣ vs A♠.

- [x] **C.P** *Learner profiles* (no sign-in). "Who's learning?" lists the
      learners on the device; each has their own stars and unlocks, kept on
      the device. Any open lesson can be replayed anytime. Per learner (gear):
      unlock everything, start over, remove. Later: link a learner to an
      account to sync across devices (see L.5).
- [ ] ~~**C.0** *Why play?*~~ Dropped 2026-12-05: a slideshow told rather than showed; the path starts at C.1. (Was: a skippable 30-second replay of a hand where the
      hidden partner is revealed (the J♦ hits the table). Shows the payoff:
      the secret partnership is what makes Sheephead different. Not a gate.)
- [x] **C.1** *Trump or fail.* Queens, jacks and diamonds are trump. The
      whole deck, one card at a time; two buttons, "Trump" and "Fail".
      Timed, 3 stars. Unlocks C.2.
- [x] **C.2** *Which card is stronger.* Stages, each its own node:
  - [x] **C.2a** One fail suit: A > 10 > K > 9. **Tens beat kings.**
  - [x] **C.2b** Low diamonds: A > 10 > K > 9 > 8 (the same pattern).
  - [x] **C.2c** Jacks ♣ > ♠ > ♥ > ♦; any jack beats any diamond.
        Memory aid: "**C**hocolate **S**hakes **H**elp **D**igestion".
  - [x] **C.2d** Queens, same suit order; any queen beats any jack.
  - [x] **C.2e** The 7♦: second only to the Q♣ (Spitzer).
  - [x] **C.2f** *Trump showdown*: trump against trump, only close calls
        (at most two places apart). Replaces a drag-to-sort ladder (decided
        2026-12-05: dragging is too much work; duels teach the same order).
  - [x] **C.2g** Mixed: the lowest trump beats the best fail card;
        same-suit fail comparisons.
  Formats rise in difficulty: pick the stronger of two → order three →
  sort the set against the clock.
- [x] **C.3** *Following suit.* A card is led; tap every card in your hand
      you may play. Feature the traps: hearts led with K♥ and J♥ in hand
      (J♥ is trump, not a heart); a jack led is a trump lead; the 7♦ and
      queens follow trump.
- [x] **C.4** *Who won the trick.* A finished trick with the lead marked;
      tap the winner. Cover four patterns: fail led and nobody follows (the
      led card wins, e.g. a 9♣), fail led and someone trumps, trump led,
      fail led and someone follows higher.
- [x] **C.5** *Points.* Sort every card into 11 / 10 / 4 / 3 / 2 / 0, the
      same way as C.1. Memory aids: A is two 1s fallen together (11); 10 is
      10; sharpen the K's ends and it has 4 points; the J has 2; Q shares
      the double E of thrEE; 9, 8, 7 are single digits, so zero. Stinger
      card: "Strength ≠ points" — the 7♦ is the second-strongest card and
      worth 0. Payoff: 120 in the deck, the picker needs 61.
- [x] **C.6** *Picking by the count* (core), the AI's pick count (v11,
      `PickCounter`, so lessons follow the AI as it changes). Decided
      2026-12-07, replacing the pick/pass and hand-comparison drills
      (testers found judging picks too hard): the count is what lets a
      player decide picking, chopping and stealing.
  - [x] **C.6a** *The count: card by card:* what one card counts (each trump
        5, then the extras). Every fourth question is the J♦ with its seat:
        what the other five cards must count to pick.
  - [x] **C.6b** *The count: the whole hand:* add up six cards in a seat;
        every fifth hand holds the J♦, which is left out.
  - [x] **C.6c** *Pick or pass by the count:* the count against the
        seat's line (20, 20, 14, 14; holding the J♦ 23, 24, 23, 15), half
        picks and half passes; the line is called our AI's, from our
        research. Graduating from C.6c means "Ready to play" on picking.
  About 15 s a question for 3 stars. A lesson already earned stays open
  when a new one is put before it.
  - [x] **C.6d** *The J♦ is never added up* (2026-12-25): the count leaves it
        out and holding it raises the number needed, in lessons and hints
        alike, so it can't be counted both as a trump and as a minus (a
        regular counted Q♥ Q♦ J♦ 10♦ K♣ 10♠ in third seat that way,
        2026-12-08).
  - [x] **C.6e** *When to pick, the fast rule* (2026-12-26, from player
        feedback): the core path now teaches only "count your trumps": 4
        first or second, 3 third or as the dealer; with the J♦ (not
        counted) 5 others, or 3 as the dealer. C.6a–c moved to the optional
        group "Advanced picking", which uses the same count as the hints.
- [x] **C.7** *Burying, basic* (core): the bury counts for the picker;
      don't bury trump; when burying points is safe.
- [x] **C.8** *Partner and chopping, the rules* (core): the J♦ holder is
      the secret partner; chop = go alone; illegal to chop holding the J♦;
      burying the J♦ must be announced.
      Reworked 2026-12-26: no more quiz questions, which repeated. Every
      question is a hand: with a secret partner, secretly alone, or a chop
      (all six trump, with the Q♣); or, when someone else picked, partner
      or defender.
- [x] **C.9** *Ready to play* (core, the payoff): a first real hand against
      the computer with hints on.

> Decided 2026-12-05: the **core path** (C.1–C.9) is only what a player
> needs before their first hand. Everything below is a **mastery branch**:
> optional, any order, never holds back the core.

> Changed 2026-12-26, from player feedback:
> - Lessons are in groups, each saying what it is for; only the group being
>   learned is open. Learning rank ("Taking tricks") ends with C.4.
> - Every hand shown is sorted as at the table (`IHandSorter`); tricks stay
>   in play order.
> - C.3: with nothing tapped the button reads "Any card is fine".
> - C.4: the trick is played out on the table, from any seat, the lead
>   marked.
> - C.14: one trick at a time; tap the card that gives a player away.
> - C.16: three in ten questions have a king as the schmear.
> - C.17: a fast rule, the same as for chopping, instead of quiz questions.

**Picker decisions**
- [x] **C.10** *Burying strategy:* why the AI buries what it does (e.g.
      keeping a fail ace), as levels like picking.
- [x] **C.11** *Chopping strategy:* when and why going alone pays.
- [x] **C.22** *Bold or timid table* (2026-12-25): third and the dealer pick
      at 20 (21 as the dealer with the J♦) when all three others are timid.
      Mastery, so it never holds back a beginner; see `AI_PRINCIPLES.md`,
      "Targets at a timid table".

**Card play** (graded by the AI's play principles, which already explain
the hint button)
- [x] **C.12** *Points in the trick:* add up a trick; then "did the picker
      make 61?"
- [x] **C.13** *Counting trump:* 14 in the deck; how many are still out and
      who has shown out (the key read).
- [x] **C.14** *Finding the partner:* who likely holds the J♦, from what was
      played (the partner-odds evidence).
- [x] **C.15** *Leading:* what the picker leads vs what a defender leads.
- [x] **C.16** *Schmearing:* giving points to a trick your side is winning.

**Table rules**
- [x] **C.17** *Stealing the blind:* who is offered it, why it is going
      alone, when it is worth it.
- [x] **C.18** *Doubles:* all pass, the K♦ cut, 60/60, and the queue.
- [x] **C.19** *Leaster*, for tables that use it.

**Scoring** (in points, never money; graded by the engine's own scorer;
scores always add up to zero). UI: the result and both teams are shown;
each player gets a + or − value to set.
- [x] **C.20a** Card points to the per-defender amount (+3 … −6).
- [x] **C.20b** 2 vs 2: who gets what.
- [x] **C.20c** Going alone: ×3 from each defender.
- [x] **C.20d** Doubles: ×2.
- [x] **C.20e** The no-trick pick penalty (not doubled).
- [x] **C.21** *Progress on every device:* signed in, each learner's stars
      are kept with the account (`/me/training`) as well as on the device,
      merged when Training opens (every learner, best stars per lesson).
      Signing in stays optional: a skippable note on "Who's learning?".

## Epic A — Acceptance tests (Dave Farley's four layers)

> One spec suite in domain language → one DSL → a protocol driver per channel
> (`CliDriver` now, server later) → the real system as a black box. See
> `CLAUDE.md` "Acceptance tests". Each later story begins with its failing spec
> (outer loop) and is driven green by inner AAID unit-test cycles.

- [x] **A.1** Configurable composition root: extract the wiring in
      `bin/sheephead.dart` into a function taking seed, round count, input and
      output; `main()` parses flags (`--seed`, `--rounds`). *Done when:* two runs with
      the same `--seed` and the same input produce identical output.
- [x] **A.2** Stated deal: a `Shuffler` variant that returns a given order, selectable
      on the deployed program (e.g. `--deal <file>`). A deliberate test hook at the
      edge, not a back door into engine state. *Done when:* a spec can say "Alice holds
      Q♣ 7♦ …" and the CLI deals exactly that.
- [ ] **A.3** Test-controlled seats: a mode where the driver controls every seat
      (hot-seat / scripted) instead of three `RandomAi`s. *Done when:* a spec can say
      "Bob passes, Carol picks."
- [x] **A.4** Plain output mode (`--plain`): no ANSI clear-screen, stable labels, so the
      driver parses text, not screen paint. *Done when:* the driver reads a phase and
      hand from plain output without stripping escape codes.
- [ ] **A.5** `packages/sheephead_acceptance` with `specs/`, `dsl/`, `drivers/`; wired into
      `tool/test_all.sh` and CI. *Done when:* an empty suite runs green in CI.
- [ ] **A.6** Walking skeleton: one spec end-to-end through `CliDriver`, e.g. "the
      picker must bury exactly two cards." Build A.1–A.5 in their simplest form to
      make it pass. *Done when:* the spec fails if the bury rule is broken and passes
      otherwise.
- [ ] **A.7** *(later)* Optional in-process `EngineDriver` for fast feedback, and a
      subprocess mode for `CliDriver` that runs the real binary (production-like).

---

## Epic D — Decomposition behind contracts

> Bring the code in line with `CLAUDE.md` "Design rules": classes depend only on
> interfaces and DTOs, only factories construct, no mixins, DTOs are pure data,
> 2–3 collaborators per class. Each story is a behavior-preserving refactor, one
> small change with every gate green. Work from the leaves of the dependency
> graph upward, so each class extracted only depends on contracts that already
> exist. New collaborators are driven out test-first against fakes.

**Safety net first**
- [x] **D.1** Do **A.1** (composition root, `--seed`), then add an end-to-end smoke
      test that runs the real `main` with a fixed seed and scripted input.
      *Done when:* the smoke test plays one full hand and fails if the wiring in
      `main` breaks.

**Engine leaves**
- [x] **D.2** `ITrumpEvaluator` replaces the static `TrumpEvaluator` methods
      (Spitzer implementation, behavior unchanged). *Done when:* no code calls
      `TrumpEvaluator.` statically. Making the evaluator config-aware stays in
      Epic 1.
- [x] **D.3** `ITrickResolver` replaces static `TrickResolver.winner` and takes an
      `ITrumpEvaluator`.
- [x] **D.4** `IHandScorer` takes over `_computeScores` from the session.
- [ ] **D.5** `IDeckProvider` replaces `DeckComposition.spitzer()`.
      *Done when:* `DeckComposition` is pure data.
- [ ] **D.6** Strip `==`, `hashCode` and `label` from `Card`, `PlayerId`,
      `PlayerScore` and `SeatedPlayer`. Replace them with interfaces where needed
      (`ICardFormatter` in the CLI, a card-equality contract wherever
      `contains`/`remove` relied on `==`) and with test matchers.
      *Done when:* every DTO passes the pure-data definition.
- [x] **D.7** `IDealer` (uses `IShuffler` and `IDeckProvider`) takes over `_deal`.

**Engine core**
- [x] **D.8** `IEventReducer`: the pure `apply(state, event)` and its four helpers
      move out of the session.
- [x] **D.9** `IViewProjector` takes over `viewFor`, `_phaseFor`, `_opponent` and
      `_isMyTurnToAct`. `deriveViewDto` leaves `player_view.dto.dart`.
      *Done when:* that file imports no engine internals.
- [x] **D.10** One validator per command (pass, pick, bury, play card, steal,
      decline steal) behind contracts (`ICardPlayRules` holds follow-suit,
      `IBuryRules` holds the chop/J♦ rules), plus an `ICommandRouter` that
      switches over `CommandDto`.
- [x] **D.11** `IGameStateStore` is the single owner of `MasterGameState`: it folds
      events and notifies observers.
- [x] **D.12** `SheepheadGameSession` becomes a thin coordinator (router, store,
      projector), and an `EngineFactory` builds the object graph.
      *Done when:* the session constructs nothing.

**CLI**
- [ ] **D.13** Replace the `TableLayout`, `PickPhaseLabel` and `TrickPhaseLabel`
      mixins with injected `ITableRenderer` and `IPhaseLabel` delegates.
- [x] **D.14** `IGamePhaseFactory` replaces `selectPhase` and is injected into the
      presenter.
- [ ] **D.15** `IBurySelection`: one owner gates the pending bury choice, replacing
      the mutable `BurySelection` bag shared through `main`.
- [x] **D.16** `CliFactory` builds the CLI graph. `main` shrinks to parsing flags,
      calling the factories and starting the terminal, kept humble and covered
      by D.1. *Done when:* the class map shows no concrete dependencies outside
      factories and `main`.

## Notes / parking lot

### Per-player UI preferences (tabled, not in scope yet)

Distinct from `GameConfig` (which governs rules for all players equally), each
player has personal display preferences that affect only their own view. Two
categories:

**Cosmetic / pacing:**
- Delay between events (0 = instant, N seconds = animated); used when events
  arrive faster than the player wants to read them.
- Manual advance at trick-end (press Enter) vs. auto-advance after a fixed
  delay.
- Card sort order, color scheme, font size (future app concern).

**Informational overlays** (some can be locked off by the host for fairness):
- Running point totals per player/team after each trick.
- Trump counter: how many trump have been played / how many remain.
- Boss-card indicator: which card currently wins if led.
- AI coaching hints: "this card is likely to take the trick" etc.
- Partner-reveal hints (who probably holds J♦ based on play so far).

**Host-level gating:** A game host may disable specific overlays globally
(e.g., no coaching hints in a competitive game) regardless of individual
preference. Individual preferences apply only within what the host permits.

Design note: these preferences live outside `GameConfig` and outside the
engine entirely. The CLI/app layer owns them. The engine's `PlayerView`
provides the raw data; the UI layer decides what derived information to surface
and how.

### Display pacing / view buffer (tabled)

When `GameObserver.onChanged()` fires faster than the UI wants to show each
state (e.g., three AI plays in rapid succession), the presenter needs an
internal buffer of `PlayerView` snapshots — one captured per `onChanged()` call
— that it replays at the player's configured rate rather than rendering them all
at once. The trick-end manual-advance (BACKLOG 13.8) is the simplest form of
this; a timed delay between snapshots is a generalization. Design this when
implementing 13.8.

- 5-player online with the dealer sitting out → a `seating`/`dealerPlays` config concern;
  design `GameConfig` so this is data, not a new code path.
- Replay/analysis tools fall out of `MasterGameState` history "for free" later.
- Keep a `variants/` folder of named `GameConfig` builders: `spitzer4()`,
  `houseRulesGaylord()`, etc. Your community's rules are just another entry.
- `PlayerProfile`: cross-game opponent modeling (e.g., "this player picks aggressively"),
  derived from a completed session's event history but persisted *outside* the engine
  (CLI/server territory), not an engine concept. Far-future idea, not blocking current work.
- `Session`: chains multiple back-to-back bounded sessions for a casual table that wants to
  keep playing past one agreed round count, optionally carrying cumulative tally forward.
  Not designed yet — parked.

### Training & teaching ideas (from `features.md`)

- **Outcome-so-far callouts:** announce what is already certain as play goes on
  (e.g. "schneider" once the points taken guarantee it).
- **Auto lay-down (host option):** end the hand as soon as one player provably
  takes every remaining trick, i.e. once an attentive player *could* have known.
- **Puzzles:** deals where optimal play reaches a stated best outcome ("best possible:
  schneider"). Only deals where the right choice never leads to a bad result by
  chance. They teach principles, so the AI's reasoning has to be trusted first. Find
  candidate hands where the AI beats `RandomAi` by a wide margin.
- **AI refinement loop:** hard-coded AI v1 → train a learning AI against it → capture
  where the learner deviates in the same situation → encode as hard-coded v2 →
  confirm by simulation that v2 beats v1 → repeat.

- [x] **ML.1** Ship the learned card player as `AiKind.strongest` (s2_c): engine
      encoder + network, weights generated into the engine, "Computer: Strongest"
      in the web app. +6.98 points a game vs three rules AIs.
- [x] **ML.2** (first round: v7, +1.40 vs v6) Distil the network back into principles: mine the decisions where
      s2_c and v6 disagree, turn the recurring ones into `IPlayPrinciple`s that can
      explain themselves, and keep each only if it wins a 12,000-game duel.
- [ ] **ML.3** *Decision bank.* Store a large set of decisions with a value for
      every legal card: sample deals consistent with what the player has seen,
      solve each exactly with a face-up ("double dummy") solver, and average. Then
      score any rule set instantly by the points its choices lose against the best
      card (a lookup, not a 12,000-game duel), and duel only the promising ones.
      Start with the ~1M look-ahead-labelled decisions already produced by
      `label.dart`; check the scorer ranks known duel results the same way first.

