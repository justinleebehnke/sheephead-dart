# Card-play principles found by look-ahead

How these were found: one **look-ahead** AI plays against three copies of
the **principled** AI. Look-ahead samples the hidden cards many times, plays
each option out, and its imagined players act only on what is public to
them. A principle stays only if it **closes the gap**, i.e. lowers
look-ahead's average points a game. Where look-ahead's own preference is a
near-tie, the maintainer's rules decide.

Burying and stealing are still `guide`'s throughout. Picking is `guide`'s
plus the one J♦ filter below (principle 0).

## The current standard: v24 (`AiKind.rules`, 2026-12-31)

Each version is the last plus changes that won a 12,000-game duel. **From
2026-12-08 the duel is a duplicate-deal duel with a 95% confidence
interval, run against the robustness panel** (`tool/ml/duel.sh`; see
CLAUDE.md and `BACKLOG.md` Epic R); the results before v15 used the older
one-seat method:

| Version | Adds | Duel vs previous |
|---|---|---|
| v6 | Picking by seat, `guide`'s bury and chop, principled card play | (see below) |
| v7 | `PickerLeadsJack`, `TrumpInForFriend`, `ShedFewestTrumpPoints` (from the network) | +1.40 |
| v8 | **Keep the fail ace** in the bury (`aceKeepWorth` 12, not 3) | +0.92 |
| v9 | **Make them pay** (`MakeThemPay`): trump with a jack or better, not a low diamond, when a player still to play has shown out of the suit | +0.05 (8/8 chunks positive) |
| v9.1 | **Thou shalt not risk thine only schmear**: a defender schmears only to a friend at most 30% likely to be the hidden partner (`SafeSchmear.partnerDoubtLimit`) | +0.017, within noise: **shipped for teaching** |
| v10 | **Pick by the count** (`CountPickAdvisor`), replacing the guide's pick shapes and the seat adjuster; see "Picking by a count" below | +1.12, +1.38 (two seed sets) |
| v11 | **Steal and chop by the count** (`StealAdvisor`, `GuideBuryAdvisor.chopCounts`): steal at 33+; chop when the six cards kept count 32+ (33+ after picking second); see "Stealing and chopping by the count" below | +2.10, +1.98, +2.02, +2.36 (four seed sets) |
| v12 | **A picker takes a trick** (`PickerTakesATrick`): a picker with no trick yet, playing last to a trick they can win, takes it with their cheapest winning card, even from a friend; see "A picker takes a trick" below | +0.11, +0.10 (two seed sets) |
| v13 | **Keep the J♦ hidden** (`KeepPartnerCardHidden`): a picker secretly holding the J♦ leads an equal card instead (same points, no unseen card ranked between, e.g. the J♥); narrowed 2026-12-08; see "Keep the J♦ hidden" below | +0.54, +0.66 (two seed sets) |
| v14 | **Bank sure points** (`BankSurePoints`): playing last to a trick it wins, win with the richest winning card, never a queen, jack or the 7♦; see "The points target" below | +0.69, +0.53 (two seed sets) |
| v15 | v14 with **Keep the J♦ hidden** narrowed to equal cards (see "Keep the J♦ hidden", *Narrowed*) | +0.39 ±0.09 vs `cur`; loses to no panel opponent |
| v16 | **Second hand low** (`SecondHandLow`) and **the picker takes a rich trick second with a queen** (`PickerSecondQueen`), both from counterfactual mining; see "Counterfactual mining" | +0.53 ±0.05 and +0.33 ±0.10 vs `cur`; neither loses to any panel opponent |
| v17 | **Keep your top trump** (`KeepTopTrump`): a defender or partner doesn't schmear a queen, the Q♣ or the 7♦ onto a trick its side already has for sure; gives the richest card below the queens instead; see "Keep your top trump" below | +0.27 ±0.05 vs `cur`; +0.31 to +0.54 against the rest of the panel; loses to none |
| v18 | **Trump in for sure** (`TrumpInSure`): trumping a friend's fail card with an enemy still to play, a defender or partner uses its lowest trump that no trump still out can beat, when it holds one; see "Trump in for sure" below | +0.36 ±0.05 vs `cur` (v17); +0.24 to +0.37 against the rest of the panel; loses to none |
| v19 | **The count follows the trump order** (`PickCounter`): red queens 6, K♦/9♦/8♦ 4, needed counts refitted, and the J♦ is an ordinary jack toward stealing; see "The count follows the trump order" below | +0.80 ±0.14 vs `cur` (v18); +0.51 to +0.80 against the rest of the panel; loses to none |
| v20 | **Steal by who picked** (`PickCounter.stealThresholds`): steal at 35 from a first-seat picker, 34 from second, 33 from third; see "Steal by who picked" below | +0.030 ±0.012 vs `cur` (v19); +0.027 to +0.041 against the rest of the panel; loses to none |
| v21 | **Tighten up at a timid table** (`TimidTableReader`): after two signs that the others pass good hands, pick by the timid-table targets (20 from every seat); see "Noticing a timid table" below | 0.00 vs `cur` (v20); +0.43 ±0.34 against three needing 5 more, +3.84 ±0.61 needing 7 more; loses to none |
| v22 (not shipped) | **Schmear by the maintainer's rules** and **open with another jack**: see "Two fixes from player reports" below | +0.11 ±0.08 vs v21, +0.12 ±0.08 vs noisy; **−0.10 ±0.05 vs beginners**, so it fails the panel; the maintainer's call |
| v23 (built on v22) | **Bury the richest low trump** (`BuryJudge`): when a trump has to be buried, bury the one worth the most among those that do nearly the same work; see "Bury the richest low trump" below | +0.30 ±0.12 vs `cur`; +0.07 to +0.31 against the rest of the panel; loses to none |
| v24 | **Don't waste a top trump on a friend's trick** (`KeepTopTrump`, fixed), **points to a strong friend** (`PointsToStrongFriend`) and **no ace into the picker** (`NoAceIntoPicker`); see "Do defenders work together?" below | +0.155 ±0.053 vs `cur` (v23); +0.158 (noisy), +0.031 (beginner, no clear effect), +0.157 (cur@70), +0.279 (v7) against the rest of the panel; loses to none |

v8 and v9 came from the **daily-match oracle**
(`packages/sheephead_sim/tool/daily_oracle.dart`): brute-force every line
one seat can take through a stand-alone hand against three of the AI, then
`explain` the hands where the AI fell furthest short, replaying with only
the first differing decision changed. Most gaps are hindsight (the blind's
contents); the few that survive a single-decision swap are leads for duels.
On the first 100 oracle seeds v9 scores +28 against v7's −26 (same v7
opponents; best possible +568), better on 4 hands, worse on none.

Tested from the oracle and **not** kept: last to choose always picks
(+0.06, mixed), third seat with the J♦ from strength 9 (−0.27), chop from
strength 11 (−4.44), make them pay always (−0.25 picker, −0.09 all) or on
a rich trick (−0.23).

## Scoreboard (look-ahead's points a game; lower is better for us)

| Opponents (×3)                               | Games  | Look-ahead |
|----------------------------------------------|--------|------------|
| `guide` (shipped)                            | 12,000 | +15.2      |
| Principled v1 (first draft)                  | 12,000 | +16.1      |
| Principled v2 (card-play principles 1–11)    | 12,000 | +7.2       |
| Principled v3 (v2 + principle 0)             | 12,000 | +2.0       |
| **Principled v6 (final exam)**               | 12,000 | **−0.4**   |

v3 closes about 87% of the gap that `guide` leaves. v6 closes all of it:
look-ahead now trails slightly, within noise (chunks spread ±1.0). Caveat:
look-ahead picks and buries by `guide`'s rules, while v6 also has better picking,
so part of v6's edge is picking. On card play alone, the two are roughly
level. v6 against 3× `guide` scores +11.5, and against 3× random +180.1.

Noise: about ±0.4 at 12,000 games and ±0.6 at 6,000.

## Principles kept

### Picking

0. **Holding the J♦, pick only a strong hand** (strength 11 or more on
   `HandEvaluator`'s scale). Holding the J♦ forces you alone, which needs about
   2 more trump than a 2v2 hand (pick study: alone with 5 trump after the bury
   loses 45%; with 6 trump it wins). Cuts look-ahead from +7.2 to **+2.0**.
   Thresholds of 10 and 12 do about as well (+2.0 and +2.1).

Each line gives the change in look-ahead's points a game when the principle
is switched off (6,000 games). A positive number means the principle helps.

### Picker

1. **Lead your highest trump** to pull trump out. Look-ahead itself prefers
   to lead low, but that only works if you can read the play afterwards. For
   a rule player, leading high is much better: **+3.4**.
2. **Cash the boss trump** once 8 or fewer trump are still out (kept from
   look-ahead, untested on its own).

### Defenders

3. **Lead a fail ace first**, preferring a suit not yet led: **+1.7**.
4. **Otherwise lead your highest-point fail** (`guide`'s rule): **+1.1**.
   Look-ahead seemed to prefer low fail, but rule players do better leading
   points.
5. **Never lead trump while you hold fail.** It bleeds your friends' trump
   (maintainer's rule; look-ahead's trump leads were near-ties: median edge
   0.19 points).
6. **Don't cash the boss trump late as a defender either**: switching it on
   cost **0.9**. With v2's other rules, the effect is within noise.

### Everyone, following

7. **Win as cheaply as you can.** Never "take it with a card nobody can
   beat" just to be safe. That idea alone cost **4.5** points a game. A
   friend behind you can still save the trick, and the high trump is worth
   more later.
8. **Schmear when your side has the trick for sure:** you're last, nothing
   unseen beats it, or everyone left to play is a friend: **+1.9**.
9. **"Unsure? The picker is your enemy."** A defender treats every non-picker
   as a friend until the J♦ shows. That is what makes principle 8 fire behind
   a player who has just beaten the picker. It agrees with the maintainer's
   rules: a player who beats your enemy is your friend; don't trump over
   them.
10. **Cover a friend high when an enemy is still to play** and the trick is
    worth 10 or more, using a top trump (rank 10 or higher): **+1.2**.
11. **Can't win? Throw your cheapest card.**

## Since v3: principled-against-principled duels

Look-ahead is too slow for routine testing. A candidate principle is now
tested in a duel: one v3 player with the principle added, in one seat,
against three plain v3 players, over 12,000 seeded games (about 25 seconds).
Look-ahead stays as an occasional final exam and as a source of ideas
(shadow study: 126,823 choices, 53% agreement).

| Candidate (added to v3)                                               | Duel result     |
|-----------------------------------------------------------------------|-----------------|
| Control (plain v3)                                                    | +0.05           |
| **Can't win a trump trick: play your lowest-ranked trump, keep high** | **+1.94: kept** |
| Picker trumps in high (queen or better) with players behind           | −3.61           |
| Picker trumps in high (jack or better)                                | −2.68           |
| Picker without the boss leads a middle trump                          | +0.04           |
| Picker alone with the boss leads a low fail first                     | +0.25 (noise?)  |
| Picker with the boss throws a fail on a trick worth 4 or less         | +0.06           |
| Keep a stopper when you can't win                                     | +0.06           |

**v4 = v3 + "keep your high trump".** It matches the documented maxim "keep
a high trump rather than give up points" (sheepsheadrules.com).

"Trump in high" was look-ahead's top shadow cluster, and it fits the
"go high or go home" maxim, yet as a rule it loses badly. What look-ahead does
in a position isn't automatically a principle that works for a rule player.

## Documented principles, dueled against v4

Sources: sheepshead.org "Ten Commandments", sheepsheadrules.com, Board Game
Arena tips. These are mostly written for 5-handed call-ace play, translated
here to 4-handed J♦ Spitzer. 12,000-game duels: the control reads +0.08,
and the noise is about ±0.2.

| Candidate (added to v4)                                                      | Duel  |
|------------------------------------------------------------------------------|-------|
| "Thou shalt not risk thy only schmear" (don't lead a ten while its ace is out) | +0.02 |
| Defense: "Short to, long through" (maintainer's name for it): long suit through the picker, short when the picker plays last | +0.15 |
| Defense: lead a fail suit again once it has been led                         | +0.12 |
| Defense: no point-card leads when the picker plays last                      | +0.20 |
| Partner: play the J♦ only when there are points on the trick                 | −0.03 |
| Partner: feed the picker points when they play high trump                    | −0.00 |
| Picker alone with the boss leads a low fail first                            | +0.20 |

**Stacked, over 48,000 games:** control +0.09; the three defensive-lead
rules together +0.29; with the lone-picker rule added, +0.32. So the defensive
leads are worth about **+0.2 points a game together**: small but consistent.
The lone-picker rule adds nothing on top. **v5 = v4 plus the three defensive
leads** (provisional).

The other documented maxims are neutral here. They may matter more in 5-handed
play, or against human habits that v4 doesn't have.

## Bury and chop, dueled against v5

The bury weights are robust: every variant was within noise of the control
(+0.20). Variants tried: suit penalty 5 or 30, weak suits only, cost per fail
card kept, ace value 0 or 10, double point weight.

The chop rule (4 sure tricks, or strength 12 or more) is a clear optimum:

| Chop variant                 | Duel   |
|------------------------------|--------|
| Strength 11                  | −2.72  |
| Strength 13                  | −1.16  |
| 3 or 5 sure tricks           | +0.23 / +0.20 |
| 6 trump kept                 | −2.14  |
| 7 trump kept                 | −10.79 |

## Picking at the margin: counterfactual study

Method: 4,000 games of v5. Each pick or pass decision (strength 5–14,
132,060 decisions) is replayed with only that decision flipped, and the
decider's score is compared once the deal is resolved. Everything before the
flip is identical, so the difference is that decision's true value.

Break-even strength by seat (where picking starts to pay):

| Seat   | Break-even | v5's behaviour at the margin                          |
|--------|------------|-------------------------------------------------------|
| First  | about 10   | picks 59–69% of strength 8–9 hands, losing 2–4 a pick |
| Second | about 10   | picks 62% of strength-9 hands (−2.3)                  |
| Third  | about 8    | 3 trump with aces or tens: picking pays +1.3 to +2.6  |
| Dealer | about 6    | strength 7–9 pays +2 to +4.6; with the J♦ at 9–10, +4.8 |

Aces and tens matter: from the first seat with 3 trump, picking is worth
−2.4 with no aces or tens and +0.3 with three.

What survived as duels against v5 (12,000 games; control +0.20):

| Pick change                                                  | Duel  |
|--------------------------------------------------------------|-------|
| Pure strength threshold by seat (replacing the patterns)     | −1.37 |
| Same, counting fail tens                                     | −0.65 |
| First and second seats: light hands only at strength 10+     | +0.00 |
| Dealer also picks at strength 7 / 8                          | +0.33 / +0.32 |
| Third seat also picks at strength 9 / 8                      | +0.33 / +0.44 |
| Dealer holding the J♦ picks from strength 9 / 10 (others 11) | +0.44 / +0.38 |

**v6 = v5 + dealer picks from 8, third seat from 8, dealer with the J♦ from 9.**
Over 48,000 games: **+0.81**, against +0.09 for the control.

Picking *looser* late pays. Picking tighter early doesn't, even though the
counterfactual said so: the patterns already separate the good light hands
from the bad ones better than strength does.

## Tested and not kept (12,000 games, same seeds, on top of v3)

- **Keep a stopper** when you can't win the trick (discard from suits already
  led or that the picker has shown out of): +2.2 against +2.0. No gain. My
  version may be too crude; it's worth revisiting with suit lengths.
- **No "four trump" picks, and a tighter first seat** (light hands only at
  strength 10 or more), together with the stopper rule: +2.75. No gain on
  top of the J♦ rule. The J♦ rule already removes most of the bad light picks.
- **The partner leads fail instead of trump:** +7.14 against +7.21 (v2). No effect.

## Open questions and candidates

- **Bury and chop by principle:** still `guide`'s, and not yet tested against
  look-ahead.
- **Lead high trump from a sequence** to draw schmears (deception). Needs
  belief tracking.
- **Playing to the 31/61/91 thresholds.** Look-ahead scores outcomes on the
  payout table; the principled AI ignores the thresholds so far.

## Built: v6 is `AiKind.rules`

v6 now lives in `packages/sheephead_engine/lib/src/ai/principles/`. It is the
default opponent, every server computer seat, and the hint advisor. It was
verified against the prototype: identical results over 12,000 games.

- **Pick:** `GuidePickAdvisor` (the beginner-guide patterns weighed by seat),
  wrapped by `SeatPickAdjuster` (the third seat and dealer pick from strength
  8; a J♦ hand needs 11, or 9 for the dealer).
- **Bury and chop:** `GuideBuryAdvisor`. **Steal:** `StealAdvisor` (strength 13).
- **Play:** `PrincipledPlayAdvisor`. `TableReader` turns the view into a
  `TableReadDto`: everything the player knows from every card played so far.
  The ordered `IPlayPrinciple`s then go `LeasterPlay`, `PickerCashesBoss`,
  `PickerLeadsHighTrump`, `PartnerLeadsTrump`, `LeadFailAce`,
  `DefenderLeadsFail`, `DefenderLeadsTrump`, `LeadCheapest`, `SafeSchmear`,
  `CoverFriend`, `GiveLittleToFriend`, `WinCheaply`, `KeepHighTrump`,
  `ThrowCheapest`. The first that applies picks the card and explains why.

The simulation prototypes (look-ahead, shadow study, counterfactual flips,
duel harness) were throwaway code and are no longer in the repo. The
Leaster principle is new: it was not part of the benchmarks, because the
default all-pass rule is doubles.

## Reading the partner: calibrated odds, then used in play

`PartnerReader` gives every player's chance of being the hidden partner
(the partner-odds table setting, and from v6.1 the AI's own read). Its
numbers were first guesses, so they were measured.

**Calibration.** 12,000 v6 games were logged with who really held the J♦.
At each of a player's decisions, the estimate was compared with the truth
(about a million decisions).

- The picker secretly holds the J♦ in **22%** of partnered hands, not the
  40% a random deal would suggest, because v6 needs a stronger hand to pick
  with it. The prior is now that measured rate.
- The old guesses were badly calibrated: a chip saying 60–79% was right
  80–92% of the time; one saying 10–19% was right 7% of the time.
- A free fit learned v6's own habits: a trump lead ×80–100, and a fail lead
  by a non-picker ×0 (v6's partner always leads trump). Those would mislead
  against people, so the final weights soften them by judgement: a trump
  lead ×20 and a fail lead ÷3. The rest were fitted around them:
  schmearing the picker ×1.2, beating the picker ÷5, feeding points to a
  trick the picker is losing ÷3, and trumping in on a fail lead over a
  non-picker ×1.5 (a new sign found in the data). Following a trump lead
  with a top-five trump measured ×1 and was dropped.
- Log-loss (lower is better): old 0.848, final 0.751. The final weights are
  deliberately cautious against v6: chips under 30% overstate the real
  chance, and chips over 70% understate it.
- Not following a trump lead is a certainty: that player (or the picker)
  can't hold the J♦.

**Duel.** `TableReader` treats a player as the partner once the odds reach
a threshold, replacing the old "whoever led trump" guess. One v6 with the
reader against three plain v6, 12,000 games, same seeds:

| Trust the partner at | vs control |
|---|---|
| 50% | −0.05 |
| 70% | +0.04 |
| 90% | +0.09 |

90% then took another 36,000 paired games: **+0.072 a game (standard error
0.011)**. Small, but real, so it is kept: v6 reads the partner at 90%.

**Not done yet:** tracking fail-suit voids in general (who is short in
which suit), so "short to, long through" can use what play has shown.

## Fix: against a lone picker, the J♦ is just a defender's card

When the picker chopped, or a stealer went alone, the table reader still took
whoever played the J♦ for the revealed partner. The defenders then left that
player out of their friends. For example, a defender playing last would not
schmear onto a fellow defender's winning trick. Now nobody is a revealed
partner when the picker is alone.

Duel: the fixed v6 against 3× the old reader, 12,000 games on the same seeds as
a control. Result: **+0.14** a game, with all four chunks positive (+0.11 to
+0.18).

## Learned card play: `AiKind.strongest` (network s2_c)

`AiKind.strongest` picks, buries and steals exactly like the rules AI (v6),
but chooses its cards with a small neural network: 280 features of what the
player can see → 256 → 256 → one score per card, the best legal card played.

How it was made, in rounds, each kept only if it beat the one before:

1. **Clone:** trained to copy v6's card choices (99.96% agreement; plays
   equal to v6).
2. **Look-ahead labels:** for logged decisions, every legal card was scored by
   playing the hand out over 40 deals consistent with what the player had seen;
   the network learned those scores (plus a little of v6, to stay sensible).
   Opponents were drawn from a pool (v6 variants, a noisy v6, earlier nets) so
   it would not overfit one style. Rounds s2_a → s2_b → s2_c.
3. **Exploitability check:** a challenger trained only to beat s2_b still lost
   to it, so the gains are not a narrow trick.

Panel, s2_c in one seat against three of each opponent, minus a v6 control in
the same seat on the same deals (points per game, 6,000 games each):
v6 **+6.62**, noisy v6 +5.81, s2_b +6.17, the challenger +6.40. Seated with
three s2_b it scores +2.04, so it beats its predecessor outright. Confirmed in
the engine with `sheephead_sim` (`--seats strongest,rules,rules,rules`, 3,000
games, seed 77): **+6.98** a game against three rules AIs.

The weights ship inside the engine (`lib/src/ai/learned/strongest_network.g.dart`,
generated by `tool/export_network.py`). It cannot explain its cards, so hints
stay with the rules AI. The training pipeline itself is scratch work, not in
the repo.

## v7: three principles learned from the network

A disagreement study (8,000 seeded games, every seat v6; at each card decision
both v6 and the s2_c network were asked, and each disagreement was valued by
look-ahead) found the network differs on 21% of card decisions, worth about
+128 points per 1,000 decisions, concentrated in a few situations. Each was
written as a principle a player can follow and duelled alone against v6
(12,000 games, the same deals with v6 in the seat as a paired control):

| Candidate | Duel vs v6 | Kept |
|---|---|---|
| **A. `PickerLeadsJack`**: picker on lead while the boss trump is still out leads a jack (or, with none, the lowest trump), not a queen | **+1.11** | yes |
| **B. `TrumpInForFriend`**: a friend's fail card is winning, an enemy plays after you, you can't follow: trump in with a jack (or the lowest trump) | +0.23 | yes |
| **C. `ShedFewestTrumpPoints`** (replaces `KeepHighTrump`): following trump you can't win, among jacks and lower give the fewest points, a jack rather than the A♦ or 10♦; never a queen or the 7♦ | +0.15 | yes |
| D. Picker trumps a fail lead with a jack rather than a rich low diamond | −0.91 | no |
| E. Of equal fail cards, throw from the shortest suit | +0.01 | no |

Together, **A+B+C: +1.40 a game against v6**; adding E: +1.40 (no effect).
C's first version gave away queens to save points and lost (−1.12): the
network only ever swapped a jack for the A♦ or 10♦, which the final rule
says.

Equal cards are now named together in explanations ("Throw the 9♠ or the
9♥ … either will do"), because E showed the suit choice between them makes
no measurable difference.

The network still plays about 5 points a game better than v7: the remaining
edge is spread over many smaller judgements. Further rounds of the study can
mine it.

### Tutor ideas tested against v7 (none kept)

From a human tutor app's lessons, each duelled against v7 (12,000 games, v7
as opponents and as the paired control):

| Candidate | Duel vs v7 |
|---|---|
| L. Picker leads the lowest trump (e.g. 8♦) instead of the lowest jack while the boss is out | **−2.53** |
| W. Defender leads the lowest card of the chosen fail suit (keep the higher one for later) | −0.20 |
| T. Schmear a ten before an ace (the ace might take a trick later) | −0.04 (no effect) |
| S. Keep a stopper: on defense, throw from a suit the picker is out of (≤4 points dearer) | +0.01 (no effect) |
| P. Picker leads a fail loser once 3 or fewer trump are out | −0.14 |
| F. Defender leads the suit a friend threw off | −0.02 (no effect) |
| G. Defender trumps with a jack, not a low diamond, with an enemy behind | +0.00 (no effect) |
| H. The hidden partner never plays the J♦ while another card will do | −0.22 |
| K. A picker secretly holding the J♦ never leads it as their jack, keeping it hidden (raised by the maintainer, 2026-12-02: leading it on trick one reads unlike human play) | −0.13 (but **+0.54/+0.66 against v12**, whose defenders read the partner: shipped as v13) |

L is the instructive one: a jack usually beats the low diamonds the defenders
hold, so the picker keeps the lead and can draw trump again; an 8♦ hands the
lead away. "Bleed trump" is right, but keep the lead while doing it. The
switches stay in the code (off) for future tests.

A caution on S, F and H: they are about reading and signalling. v7's
opponents in these duels don't read signals (nobody infers anything from a
partner hiding the J♦ or from a friend's discards beyond what the table read
already tracks), so a duel against v7 can't reward them. They may still help
against people; that needs human games, or opponents that read signals.

### Shipped for teaching, not for points

S (`ThrowCheapest(isStopperKept: true)`), F (`LeadFriendsThrow`) and G
(`DefenderTrumpsHigh`) made no measurable difference against v7 (+0.01,
−0.02, +0.00), so by the usual rule they would stay out. They are classic
Sheephead advice and give the hints explanations a player can learn from, at
no measurable cost, so at the maintainer's request they are on in the rules
AI. P and H, which lost, stay off.


### Disagreement study, round 2 (network vs shipped v7): leads for later

Same method as round 1, every seat playing shipped v7 (`v7:ABCSGF`), 8,000
games. The network differs on 28% of card decisions, worth about +116 points
per 1,000 decisions by look-ahead (+128 against v6). Most groups are now
coin-flips (the network better 45–55% of the time), which is what a mostly
captured edge looks like. The clear leads, not yet built or duelled:

1. **Picker last to play, trick winnable by trump: throw a fail card instead
   of trumping** (network better 74% of the time, +4.1 per decision, ~880
   cases). Likely low-value tricks the picker should let go to keep trump.
2. **Defender following a trump lead while a friend is winning: play a lower
   trump than v7's choice** (82%, +0.9, ~7,200 cases).
3. **Defender on lead with a fail ace: lead trump instead** (73%, +0.4,
   ~2,500 cases), the reverse of `LeadFailAce` in some situations.

The picker's lead itself (v7's jack vs the network's higher trump) is mixed
at 45%: no rule there yet.

### Round 2 leads, duelled against shipped v7

| Candidate | Duel vs v7 |
|---|---|
| M. `PickerLetsLowTrickGo`: picker playing last throws a fail card on a fail trick worth ≤15 rather than trumping | −0.72 |
| N. `CoverFriend(isFailLeadOnly)`: don't cover a friend's winner with a top trump on a trump lead | −0.04 (no effect) |
| **O. `DefenderLeadsLateTrump`**: defender on lead with ≤4 trump out leads trump (boss, else lowest) | **+0.14, confirmed +0.17 on fresh deals: kept** |

M is a warning about the look-ahead labels: the network was "right" 80% of
the time there, yet the rule loses. Sampled deals let the player act as if
it knows where the cards are, which flatters "safe to let it go" judgements.
The duel stays the final judge.

### Counting trump (who has shown out of trump)

The table read now records, from every trump lead, who failed to follow
(`trumpVoids`), whether the picker is out of trump, whether every enemy is,
and whether a winner is safe because everyone still to play is out of trump
(`isWinnerSafe`). Human players treat this as the single most important
thing to track. Its uses, duelled against v7:

| Candidate | Duel vs v7 |
|---|---|
| Z. `SafeSchmear(isTrumpCounted)`: schmear on a friend's trump once everyone behind is out of trump | +0.004 |
| Y. `CoverFriend(isTrumpCounted)`: don't cover a winner nobody behind can beat | +0.001 |
| X. `LeadAceIntoBarePicker`: defender leads a fail ace once the picker is out of trump | +0.000 |
| V. `PickerCashesAcesWhenEnemiesOut`: picker cashes an ace once every enemy is out of trump | +0.000 |

Exactly zero means X and V never changed a card: v7 already plays those
situations right, for other reasons (e.g. `LeadFailAce`). All four ship **for
teaching**: play is unchanged (or within noise), but the hints now give the
trump-counting reason a strong player would ("The picker showed out of trump
on a trump lead, so they have none left to trump your ace").

## Forced picking: does v7 pass up winners? (2026-12-03)

Study (`packages/sheephead_sim/tool/eager_pick.dart`): 48,000 one-hand
deals, every seat v7. The watched seat always picks when it may and always
steals when offered, and each deal is replayed from the same seed with it
playing normally, so the difference is the forced choice's value.

| What v7 would have done | n | Picking side won | Forced vs normal, a hand |
|---|---|---|---|
| Pass a pick | 14,876 | 52% | **−6.40** |
| Decline a steal | 15,741 | 4.5% | **−36.73** |

Half the passed picks would have won, but the wins pay +1 or +2 and the
losses −2 to −4 plus the no-trick penalty, so v7's passes are right. Forcing
a steal (alone, without the blind) is ruinous. The only group where forcing
paid was the last to choose with everyone passed (452 hands, won 84%,
+0.68 a hand, but passing was scored 0 there, ignoring the doubles redeal).

Duelled: **"the last to choose always picks when everyone passed"**, v7
otherwise, against v7, 12,000 games, same seeds: **+0.06** (chunks +0.15,
+0.25, −0.11, −0.05): no effect. Not kept; v7's dealer threshold
(strength 8) already takes the hands that pay. `match` takes the variant as
`v7:ABCSGFOZYXV+last`.

## Leads from the daily-match oracle (2026-12-03)

`packages/sheephead_sim/tool/daily_oracle.dart` brute-forces every line one
seat can take through a stand-alone hand against three v7s (100 seeds; a
second or so a hand). Its `explain` mode replays v7's worst hands with only
the first differing decision changed. Most big gaps were hindsight (the
blind's contents); three looked like lessons and were duelled against v7,
12,000 games, same seeds:

| Candidate (from seed) | Duel vs v7 | Chunks |
|---|---|---|
| `+void` Bury: keeping a fail ace is worth 15, not 3, so the picker buries a low fail card and keeps the ace (20) | **+0.89** | +0.64 +0.90 +1.09 +0.94 |
| `+third9` Third seat holding the J♦ picks from strength 9, like the dealer (19) | −0.27 | |
| `+chop11` Chop from strength 11, not 12 (96, 8) | **−4.44** | |

`+void` wins clearly in every chunk. The other two lose: one lucky hand is
not a rule.

Tuning `+void` (what keeping a fail ace is worth in the bury score; v7 used
3), each against v7, 12,000 games, same seeds:

| Worth | 3 (v7) | 8 | **12** | 15 | 20 | 30 |
|---|---|---|---|---|---|---|
| Duel | 0 | +0.40 | **+0.92** | +0.89 | +0.71 | −0.04 |

**Shipped: 12** (`GuideBuryAdvisor.aceKeepWorth`). 12 and 15 are level;
12 says the rule plainly: an ace in hand is worth more than its 11 points in
the bury, so a low fail card goes instead, unless burying the ace clears a
suit. The bury hint now says "Keep the A♠: an ace can take a trick of its
own, worth more than its 11 points in the bury." This makes the shipped AI
**v8 = v7 + keep the ace** (`AiKind.rules`); every `v7:` player in
`tool/ml` now buries this way too, so controls are v8.

### "Make them pay for it" (from the v8 oracle, 200 seeds; 2026-12-03)

Seeds 142 and 261: the picker trumped a fail lead with the 9♦ while players
were still to come, was overtrumped, and lost 18; trumping with a jack or
queen instead, v8 playing on, won 9 to 18. Human saying: if they overtrump
you, make them pay for it. Duelled against v8, 12,000 games, same seeds:

| Candidate | Duel vs v8 | Chunks |
|---|---|---|
| `+pay` Picker trumping a fail trick with players behind uses its weakest jack or better, never a low diamond | **−0.25** | −0.50 −0.17 −0.20 −0.14 |
| `+payall` The same for every player | −0.09 | −0.29 −0.06 −0.06 +0.03 |

Not kept. Applied every time, it spends the jacks and queens the picker
needs later to draw trump, to guard against an overtrump that often never
comes. A narrower version (only for a rich trick, or when a player behind is
known to be out of the suit) is untested.

Narrower versions, every player, against v8, 12,000 games, same seeds:

| Candidate | Duel vs v8 | Chunks |
|---|---|---|
| `+payvoid` Only when a player still to play has shown out of the led suit | **+0.06** | +0.04 +0.07 +0.08 +0.07 |
| `+payrich` Only when the trick already holds 15+ points | −0.23 | |

`+payvoid` is small but positive in every chunk: the saying holds when the
overtrump threat is known, not guessed.

Confirmed on fresh seeds (12,000 games from seed 2,000,000): **+0.04**
(chunks +0.00 +0.04 +0.10 +0.04). All eight chunks across both duels are
positive, about **+0.05 a game**.

**Shipped as `MakeThemPay`** (`lib/src/ai/principles/make_them_pay.dart`),
wrapping the principled play: when the principles pick a low diamond to
trump a fail trick and a player still to play has shown out of that suit,
it trumps with the weakest jack or better instead, and the hint says so
("The player on your left showed out of hearts earlier, so they can trump
this trick after you. Make them pay for it…"). This makes the shipped AI
**v9 = v8 + make them pay** (`AiKind.rules`). In `tool/ml`, `v7:` players
still play cards without it; add `+payvoid` to match v9.

## Thou shalt not risk thine only schmear (v9.1, shipped for teaching)

*The limit is 70% since v22; see "Two fixes from player reports".*

Found in play (2026-12-03): a hint told a defender to schmear onto a
"friend" whom the partner gauge showed as almost surely the picker's
partner. A defender counted everyone but the picker and a player at 90%+
as a friend, so a player at 85% still got the points.

Now the table read carries every player's partner odds, and `SafeSchmear`
takes a `partnerDoubtLimit`: while the partner is hidden, a defender
schmears only if the player winning the trick, and every "friend" still to
play who might overtake it, is at most that likely to be the partner. The
picker's side is unchanged, as is play once the J♦ is revealed.

Duel: one candidate against three v9, 12,000 games, the same seeds (v9 in
the same seat reads −0.747):

| Limit | vs v9 |
|---|---|
| 20% | +0.008 |
| 30% | +0.017 |
| 50% | +0.017 |
| 70% | 0.000 (identical: the 70–90% band is rare) |

Every limit is within noise (about ±0.02), so it ships at 30% **for
teaching**: it is one of Sheephead's classic rules, it costs nothing
measurable, and the hint now follows it.

## Picking by a count (v10, 2026-12-05)

*The values and needed counts below were replaced in v19; see "The count
follows the trump order".*

Goal: a pick rule a beginner can count at the table that is at least as
good as the AI's. The rule:

- every trump 5; the Q♣ 4 more (9); the 7♦ and Q♠ 2 more (7);
- the J♦ −1, but −3 in second seat and −5 in third (picking with it means
  playing alone);
- a fail ace or ten 1; a fail king or nine 0.
- Pick at 21 (first in line), 21 (second), 16 (third), 14 (dealer).

**Labels.** `sheephead_sim/tool/ml/pick_label.dart`: for each seed and
each seat that gets to choose (everyone before it passed), the engine plays
the hand twice in `GameConfig.daily()` (one hand; a pass-out is redealt),
v9.1 everywhere else: once picking, once passing. The label is the
difference. 2,627,619 decisions; seeds ending 0 or 5 held out.

**Fit.** `pick_fit.dart`: least squares on card indicators plus seat,
then whole numbers and per-seat thresholds tuned directly on points won.
Fitted values (points gained by picking; fail nine 0): Q♣ 7.8, 7♦ 6.6,
Q♠ 5.8, Q♥ 5.1, Q♦ 4.6, J♣ 4.6, J♠ 4.3, J♥ 3.9, A♦ 4.1, 10♦ 3.7, low
diamonds 3.1, fail ace 1.1, fail ten 0.7, fail king 0.2, J♦ −8.2. Trump
length is worth far more than the old 3/2/1 strength credited.

**Held out, points per decision against v9.1's picks:**

| Rule | vs v9.1 |
|---|---|
| The count (J♦ by seat) | **+0.127** |
| The count, J♦ −1 everywhere | +0.112 ± 0.006 |
| + bonus for a 4th/5th trump, a top-trump pair, voids, fail aces by seat | no gain once thresholds are tuned |
| Flexible cell model (seat × trump × top × J♦ × aces), a hand-only ceiling | ≈ +0.13 |
| The old 3/2/1 strength, best thresholds | −0.26 |

**Self-consistent.** Relabelled (1,283,542 decisions) with every seat
picking by the count: values barely move; retuning gains +0.013 held out
and loses in duels (dealer 14: 1.43, dealer 10: 1.38, unchanged: 1.49
points per game). The rule is near its own fixed point.

**Duels** (`pick_duel.dart`, `GameConfig.spitzer4()`, one counting seat
vs three v9.1, 12,000 games): +1.69 and +1.28 points per game, against
v9.1 controls of +0.57 and −0.10 on the same seeds: **+1.12 and +1.38**.

The steal still uses the old strength (13+); the count has not been
fitted to it.

**A simpler J♦ rule for teaching, tried and not kept (v11, 2026-12-07).**
"Count the J♦ 0; holding it you need 21 unless you deal" is the J♦ at
0 / 0 / −5 / 0 by seat. One seat picking that way vs three v11, 12,000
games, against all-v11 controls on the same seeds (−0.02, +0.08):

| J♦ by seat (1st, 2nd, 3rd, dealer) | Seed 1 | Seed 2 |
|---|---|---|
| 0 / 0 / −5 / 0 (the simple rule) | −0.57 | −0.35 |
| −1 / 0 / −5 / −1 (second seat only) | −0.42 | |
| 0 / −3 / −5 / 0 (first and dealer only) | −0.17 | |

Nearly all the loss is second seat: holding the J♦ there needs about 24
from the other five cards, the most of any seat (one pass seen, two
players still to be offered the steal). So the lessons teach the fitted
values, pictured as "a little at the ends, a lot in the middle".

## Stealing and chopping by the count (v11, 2026-12-05)

*The numbers below were replaced in v19; see "The count follows the trump
order".*

The same count as picking (trump 5, Q♣ 9, 7♦ and Q♠ 7, J♦ −1, fail ace or
ten 1), fitted to v10's steal offers (~680k) and chop-allowed burys (~435k),
each played out both ways in one-hand games.

- **Steal** when your hand counts **33 or more**. Held out: +0.026 ± 0.004
  per offer over v10's strength-13 rule (stealing pays on only 2–6% of
  offers; v10 stole too often).
- **Chop** when the six cards you keep count **32 or more** (33 if you
  picked second). Held out: +0.48 ± 0.02 per decision over v10's sure-trick
  and strength rule. The points buried add nothing.

Duels (one v11 seat against three v10, 12,000 games): +2.10, +1.98, +2.02,
+2.36 points a game over control. Chop alone gives +1.93/+1.89, steal alone
+0.17/+0.10. The chop threshold peaks sharply (30–34: +0.31, +1.45, +2.04,
+0.66, +0.11) because counts move in steps of about 5.

Self-consistent check (every seat v11, relabelled): steal and chop refit to
the same thresholds (a fixed point). Re-tuning the pick thresholds inside
v11 lost in duels, both looser (20/21/15/14: −0.02 to −0.13 below control)
and stricter (21/22/16/14: −0.2; 22/22/17/15: −0.5), so the pick count
stays 21/21/16/14.

## A picker takes a trick (v12, 2026-12-07)

From a triage of the 75 card plays flagged as v11 "mistakes" in the review
scenarios (`~/sheephead-backups/scenarios-v11/triage-2026-12-07.txt`, made
with `tool/ml/triage.dart`, which re-scores each flag by look-ahead played
out with v11). Eight of the flags shared one shape: the picker plays last,
a friend (often the revealed partner) is winning, and v11 schmears an ace or
ten. In all eight the picker had taken no trick, so the schmear costs the
no-trick penalty, 4 to each of three players: look-ahead's gaps were 4 to 11
points.

`PickerTakesATrick`: a picker (or stealer) with no trick yet, playing last
to a trick they can win, takes it with their cheapest winning card. Duels
(one candidate seat against three v11, 12,000 games, against an all-v11
control on the same seeds): **+0.112** (seed 900000) and **+0.101** (seed
950000). Small because the situation is rare, but consistent, and it
teaches a rule of the house: take a trick yourself before you feed your
partner.

Not yet tried: the same when the picker is not last but would surely win;
banking the A♦/10♦ when winning for sure ("candidate B" in the triage).

## Keep the J♦ hidden (v13, 2026-12-08)

Player feedback (2026-12-07): "leading the Jack of diamonds ... just
revealed to everyone that he is going alone." v7's candidate K had tried
this and lost (−0.13), with the caution that v7's defenders read nothing
from the J♦ staying hidden. Since v9.1 they do: a defender schmears only
to a friend at most 30% likely to be the hidden partner. While the J♦ is
unseen, each defender has to suspect the others, so they hold back their
points; leading it on trick one gives that away for nothing.

`KeepPartnerCardHidden` wraps the card play: a picker who holds the J♦
without having announced going alone, about to lead it, leads the lowest
other jack instead (else the lowest other trump); with no other trump the
J♦ is led. Duels (one candidate seat against three v12, 12,000 games,
against an all-v12 control on the same seeds): **+0.543** (seed 900000) and
**+0.655** (seed 950000).

Part of the gain depends on the opponents reading the partner the way v12's
defenders do; people who read the table should be fooled the same way, but
the size may differ.

**Narrowed (2026-12-08).** The duplicate-deal duel against the robustness
panel (3,000 deals each, v14 against v14 without it, 95% intervals) found
the first version losing to players who read nothing: beginner
**−0.47 ±0.10**, older AI v7 **−0.30 ±0.12** (against `cur` +0.59 ±0.16).
Swapping the J♦ for a weaker trump, or for a stronger jack, gives up real
trick-taking power, and only the hiding pays it back. Now it swaps only for
an **equal card**: a trump worth the same points with no unseen card ranked
between it and the J♦ (in hand, buried or played), nearest first; otherwise
it leads the J♦. Same panel: `cur` **+0.39 ±0.09**, `cur+noisy`
**+0.30 ±0.07**, beginner **0.00 ±0.00** (equal cards change nothing for a
player who reads nothing, as it should), `cur@70` **+0.41 ±0.09**, v7
**+0.02 ±0.01**. Kept: no loss to anyone.

## The points target (v14, 2026-12-08)

The v11 triage (candidate B) showed v11 choosing among trump by rank alone,
blind to card points and to the scoring lines. The table read now counts
the points each side has taken (`TableReadDto.sidePoints`, `enemyPoints`;
the picker's own bury counts for their side). Two candidates, each one seat
against three v13, 12,000 games, against an all-v13 control:

| Candidate | Duel vs v13 |
|---|---|
| **B1. Bank sure points** (`BankSurePoints`): playing last with a card that wins, win with the richest winning card (A♦, 10♦, K♦, or a fail ace or ten following suit), never a queen, jack or the 7♦ | **+0.686, +0.530: kept (v14)** |
| B2. Win the trick that crosses a line: following with an enemy still to play, if taking this trick carries my side past its next line (picking side 31/61/91, defenders 30/60/90), win with the strongest winning card | −0.495, −0.648 |

B2 is "win as cheaply as you can" lost again in a new form: spending a top
trump to make sure of a line costs more later than the line is worth.
Still to try with the points read: giving up the pointless 7♦ late in a
hand when points decide it, and the picker's alone lead of the A♦ vs the
7♦ (both from the triage).


## Counterfactual mining (2026-12-09)

`sheephead_sim/tool/ml/mine.dart` replays every v15 decision in stand-alone
hands once per alternative (the AI playing on) and totals the gain per
situation: role, position, who is winning, points on the table, trick,
card kinds. Every alternative counts, losses too, so a situation's mean is
an estimate across deals rather than hindsight. 68,800 deals (×4 seats);
`mine_report` ranks the situations clearing zero at z 3.5. The top four
were duelled (duplicate deals, robustness panel, 3,000 deals each,
95% intervals):

| Candidate | cur | noisy | beginner | cur@70 | v7 | |
|---|---|---|---|---|---|---|
| **Second hand low** (below) | +0.53 ±0.05 | +0.50 ±0.06 | +0.48 ±0.06 | +0.54 ±0.05 | +0.51 ±0.05 | kept |
| Picker second takes 10+ with a queen, not the A♦/10♦ | +0.33 ±0.10 | +0.26 ±0.10 | +0.04 ±0.05 | +0.32 ±0.10 | +0.31 ±0.10 | passes |
| Defender doesn't lead a fail ace into a picker last | +0.15 ±0.05 | +0.15 ±0.05 | +0.02 ±0.04 | +0.15 ±0.05 | +0.15 ±0.05 | passes |
| A lone picker leads queens, not lower trump | +0.12 ±0.18 | +0.24 ±0.17 | **−0.77 ±0.09** | +0.12 ±0.18 | +0.13 ±0.18 | rejected |

The miner's per-decision gains overstate a rule's worth in whole games
(the lone-picker rule mined at +0.4 to +3.7 a decision): mining finds
leads, the duel decides.

## Second hand low (2026-12-09)

`SecondHandLow` wraps the card play: a defender second to a trick an enemy
is winning, with under 10 points on it, about to take it with a queen or
better, plays their lowest low diamond instead (a trump below the jacks
worth under 10); with none it keeps the queen. Two players still to play
can overtrump, and there is little to win, so the queen is better saved.
Gains against every opponent type, beginners included, so it does not
rest on anyone reading the table.

## The picker takes a rich trick second with a queen (2026-12-10)

`PickerSecondQueen` wraps the card play: the picker second to a trick an
enemy is winning, with 10 or more points on it, about to take it with the
A♦ or 10♦, takes it with their lowest queen or better instead; with none
it keeps the diamond. Two players still to play could overtrump, and the
diamond's own 10 or 11 points would go with the trick. Duels +0.26 to
+0.33 against the AI opponents and no effect against beginners (see
"Counterfactual mining").

## Keep your top trump (v17, 2026-12-19)

`KeepTopTrump` wraps the card play: a defender or the picker's partner,
on a trick a friend is winning that nobody still to play can take, about
to schmear a queen or better (the Q♣, the 7♦, any queen), gives the
richest card below the queens instead; with none, it plays the queen.
`SafeSchmear` counts a trump queen as 3 points and a jack as 2, so it
gave up a trick-winner for one point.

Found from a player's report (table C3N4, 2026-12-19): seat 0 schmeared
the Q♣ onto a teammate's sure 7♦ against a chopping picker. Keeping it
(the J♣ instead) would have won trick 4 with the Q♣ and set the picker:
+6 for each defender instead of −3. In the archived games, after a human
won a trump trick against a lone picker, an AI teammate topped it with a
queen it didn't have to play 4 times in 40; in AI-only play it happens
in about 3% of such spots, so AI self-play under-represents it.

Duel (duplicate deals, 3,000 a opponent, 95% intervals):

| cur | noisy | beginner | cur@70 | v7 |
|---|---|---|---|---|
| +0.27 ±0.05 | +0.33 ±0.05 | +0.54 ±0.06 | +0.28 ±0.05 | +0.31 ±0.05 |

Tested beside it and **not** kept (same panel):

| Candidate | cur | noisy | beginner | cur@70 | v7 |
|---|---|---|---|---|---|
| Never take a trick from a friend no one after can beat, unless last (`nofriend`) | +0.02 ±0.01 | +0.02 ±0.01 | +0.07 ±0.03 | +0.02 ±0.01 | +0.03 ±0.01 |
| Never take a trick a friend is winning (`nofriendall`) | −0.70 ±0.13 | −0.82 ±0.12 | +0.24 ±0.10 | −0.69 ±0.13 | −0.56 ±0.13 |
| Picker leads the 7♦ instead of a jack or low trump (`lead7`) | +0.14 ±0.18 | +0.18 ±0.16 | −0.64 ±0.08 | +0.13 ±0.18 | −0.18 ±0.17 |
| Picker always leads the highest trump (`hilead`) | −0.55 ±0.28 | −0.30 ±0.27 | −2.95 ±0.17 | −0.56 ±0.28 | −1.19 ±0.28 |

`nofriend` gains but too little to matter beside `KeepTopTrump`, which
covers the same complaint where it costs points; taking a friend's trick
is otherwise usually right (`nofriendall`). `PickerLeadsJack` stands.

## Trump in for sure (v18, 2026-12-19)

`TrumpInSure` wraps the card play: a defender or the picker's partner
who is about to trump a friend's winning fail card, with an enemy still
to play, plays instead its lowest trump that is above every trump still
out, when it holds one. `TrumpInForFriend` trumps in with a jack or its
lowest trump, which the enemy behind can over-trump.

Found by the look-ahead disagreement study (56,843 spots against v16).
Duel against v17 (duplicate deals, 3,000 an opponent, 95% intervals):

| cur | noisy | beginner | cur@70 | v7 |
|---|---|---|---|---|
| +0.36 ±0.05 | +0.30 ±0.05 | +0.24 ±0.04 | +0.36 ±0.05 | +0.37 ±0.05 |

Tested from the same study and **not** kept (against v17):

| Candidate | cur | noisy | beginner | cur@70 | v7 |
|---|---|---|---|---|---|
| Lone picker takes a fail ace second with a queen, not a low diamond (`pickq3`) | −0.27 ±0.18 | −0.29 ±0.16 | −0.27 ±0.08 | −0.27 ±0.18 | −0.18 ±0.18 |
| Lone picker keeps its boss trump back (`alonekeepboss`) | −0.65 ±0.18 | −0.56 ±0.17 | −0.85 ±0.09 | −0.65 ±0.18 | −1.00 ±0.18 |

## The count follows the trump order (v19, 2026-12-25)

The v10 scale counted a Q♥ the same as an 8♦. The new one:

- Q♣ 9; 7♦ and Q♠ 7; **red queens 6**; J♣ J♠ J♥ A♦ 10♦ 5; **K♦ 9♦ 8♦ 4**;
  a fail ace or ten 1.
- The J♦ toward picking: −3 / −4 / −9 / −1 by seat (first, second, third,
  dealer). **Toward stealing it is a jack, 5**: its penalty is for being
  forced to play alone, and a stealer is alone anyway.
- Pick at 20 / 20 / 14 / 14, chop at 31 / 33 / 32 / 31, steal at 34
  (since v20 by the seat that picked).

**As the code, hints and lessons say it** (the same decisions, easier to
count): each trump 5 but leave out the J♦; Q♣ +4; 7♦ and Q♠ +2; red queens,
fail aces and tens +1; K♦ 9♦ 8♦ −1. Holding the J♦, pick at 23 / 24 / 23 / 15
instead. Checked on all 230,230 hands from every seat, and 400 whole games
play out identically.

**Method.** The rules for success were written before any result
(`~/ml/scale/PLAN.md`). Every seat played v18; each decision was played out
both ways. Needs were fitted on one seed range and scored on another.
Held out, points per decision (95% intervals):

| Decision | vs v18 | vs the old values with refitted needs |
|---|---|---|
| Chop | +0.111 ±0.024 | +0.093 ±0.023 |
| Steal, J♦ held | +0.043 ±0.011 | +0.043 ±0.011 |
| Pick, J♦ held | +0.155 ±0.043 | +0.079 ±0.032 |
| Pick, no J♦ | +0.022 ±0.011 | +0.016 ±0.011 |

The dealer's pick numbers (14, J♦ −1) were kept by hand: the refit asked for
10–11, the known artefact of one-hand games that redeal a pass-out.

**Duels against v18** (duplicate deals, 95% intervals). Parts, 4,200 deals:
chop +0.41 ±0.13, steal +0.08 ±0.03, pick +0.38 ±0.15, all three +0.87
±0.19. All three, 8,400 fresh deals an opponent:

| cur | noisy | beginner | cur@70 | v7 |
|---|---|---|---|---|
| +0.80 ±0.14 | +0.80 ±0.14 | +0.51 ±0.13 | +0.79 ±0.14 | +0.66 ±0.13 |

At a table where everyone plays v19, one seat going back to the v18 numbers
loses 0.88 ±0.20 a game (4,200 fresh deals), so v19 is stable against it.

**Also tried:** a steeper scale (Q♣ 10, 7♦ and Q♠ 8, the rest as above).
Level with this one held out (chop +0.107 ±0.025) and in the chop duel
(+0.34 ±0.14), so the scale closer to the old one ships: easier to learn.

### Targets at a timid table (the AI uses them since v21)

The late targets (14, and 15 beside the J♦ as the dealer) lean on what the
passes say. When all three passed by this count, the dealer with 15 beside
the J♦ knows the blind holds at least 12 of the count's 78 points
(78 − 19 − 19 − 13 − 15). If the others pass good hands, that is false.

The AI picks about as light as pays, so it is the bold end of the scale.
Timid opponents were modelled as v19 needing more to pick, in every seat.
Best target by playing hands both ways (rough, within a point or two):

| Others need | First / second | Third | Dealer | Dealer, J♦ held |
|---|---|---|---|---|
| +0 (v19) | 20 / 20 | 14 | 14 | 15 |
| +5 (a trump more) | 20 / 20 | 19 | 21 | 20–21 |
| +10 (two more) | 20 / 20 | 23 | 23 | 22 |

With the J♦, the first three seats stay within a point of 23 / 24 / 23.

**The rule for people:** if all three others are timid, pick at 20 from
every seat (with the J♦ 23 / 24 / 23 / 21); otherwise use the AI's targets.
Duplicate deals, that rule against v19's targets, points per game:

| Opponents | Deals | 20 in the late seats | 17 in the late seats |
|---|---|---|---|
| three at +0 | 849 | −0.85 ±0.29 | |
| three at +3 | 2,912 | −0.35 ±0.32 | +0.18 ±0.21 |
| three at +5 | 2,777 | **+1.42 ±0.48** | |
| three at +10 | 636 | **+16.6 ±2.1** | |
| one at +5 (raised only once they passed) | 2,745 | −0.59 ±0.23 | −0.10 ±0.14 |
| two at +5 | 5,052 | −0.16 ±0.26 | +0.22 ±0.17 |

17 is not worth a third setting: its one gain is tiny and was the best of
three tries. Copying timid players does not work either: at the +5 table,
needing +5 oneself is 1.93 ±0.52 a game worse than v19's targets.

**Not tested:** one or two +10 players among bold ones; chop and steal
targets at a timid table; real timid players, who may differ in more
than their picking. Scripts and results: `~/ml/scale/`.

## Steal by who picked (v20, 2026-12-27)

From "Sheephead V5", a strategy written outside this project. The later the
picker chose, the weaker the hand they may have picked with, so the less it
takes to steal: **35** when first seat picked, **34** second, **33** third.
Card values are v19's. Duplicate deals, 20,000 an opponent, 95% intervals:

| cur | noisy | beginner | cur@70 | v7 |
|---|---|---|---|---|
| +0.030 ±0.012 | +0.029 ±0.012 | +0.041 ±0.014 | +0.027 ±0.013 | +0.029 ±0.012 |

At a table where everyone steals this way, one seat going back to 34 loses
0.032 ±0.013 a game (20,000 fresh deals), so it is stable. The gain is real
but under the 0.05 minimum set for these tests; the maintainer chose to keep
it, as it costs nothing extra to count. Only 35/34/33 was tried.

The rest of V5 was tested one rule at a time against v19 and **not** kept
(V5's card values: J♣ 6, 10♦ 4, at most two fail tens and 3 fail points):

| Rule | vs `cur` | |
|---|---|---|
| Dealer picks at 11 (12 with the J♦) | +0.014 ±0.014 | too small |
| +1 toward picking in the first three seats for two of the top three trump (Q♣ or 7♦ in third) | +0.026 ±0.025 (60,000 deals) | too small |
| Chop at 32 in first seat | +0.084 ±0.051 | beginner **−0.99 ±0.05**, noisy −0.07 ±0.05, v7 −0.13 ±0.05 |
| V5 card values toward chopping, v19's numbers | +0.017 ±0.020 (100,000 deals) | too small; +0.15 ±0.04 vs beginner |

Its burying matched ours then (before v23). Its numbers for tight passers were not tested.
Rules, seeds and results: `~/ml/v5/PLAN.md`.

## Noticing a timid table (v21, 2026-12-30)

The maintainer's in-person table passes out about 8 hands in 50. Four of our
AI pass out 1 in 500; four players needing 5 more on the count, 15%. In 184
pick decisions from archived full games online, people needed about 2.5 more
than the AI (95% interval 1 to 3.5). Against timid players v20 only broke
even: its low late targets assume a pass means a weak hand.

**The rule.** Two signs in a game make the table timid, and from then on the
AI picks by the timid-table targets. A sign is a hand everyone passed, or a
hand another player passed that counted 3 or more over what their seat needs,
judged once they have played it face up. The engine keeps both facts for every
player (`PlayerView.passOuts`, `passedHands`), so hints follow the same rule
and say why. One-hand games (daily, tournament, ranked against the computer)
have no earlier hand, so nothing changes there.

Points a game against v20, duplicate deals, two independent runs together
(8,400 games a table, 95% intervals):

| The other three | v21 − v20 |
|---|---|
| v20 | 0.00 ±0.00 |
| need 3 more | −0.02 ±0.06 |
| need 5 more | **+0.43 ±0.34** |
| need 7 more | **+3.84 ±0.61** |
| need 2.5 more, wavering | −0.02 ±0.16 |
| need 5 more, wavering | **+1.73 ±0.43** |
| v20, +5 and +7 | **+0.37 ±0.26** |
| two v20, one +7 | +0.02 ±0.12 |
| beginners | −0.07 ±0.10 |
| "queen plus 3" | −0.04 ±0.18 |

In one of the two runs beginners came out at −0.13 ±0.12; together the
interval reaches zero.

**Tried and not kept:** switching at the first sign (one timid player sets it
off: −0.37 ±0.30 with two v20 and one +7); estimating each player's timidity
and sliding the target (−0.18 ±0.16 against v20, no better at timid tables);
one pass-out or two different players, and counting each player once (level
with two signs everywhere). Scripts and results: `~/ml/timid/`.

## Bury the richest low trump (v23, 2026-12-31)

From the maintainer: holding A♦ K♦ 9♦ 8♦ and a lone K♣, the hint buried 8♦ + K♣.
With the 9♦ and 8♦ in hand too, the K♦ is no stronger than the 8♦, so burying it
costs nothing and banks 4 points. The old rule always buried the lowest trump.

Duplicate deals, 1,500 an opponent (seeds 900000 to 901499), 95% intervals.
`cur` here is the duel tool's rebuild of the AI, not v22's card play:

| When a trump is buried, swap it for the richest... | cur | noisy | beginner | cur@70 | v7 |
|---|---|---|---|---|---|
| truly equal one (none missing between) | +0.15 ±0.06 | +0.13 ±0.06 | +0.04 ±0.03 | +0.15 ±0.06 | +0.11 ±0.05 |
| or one missing between | +0.28 ±0.10 | +0.27 ±0.09 | +0.05 ±0.04 | +0.28 ±0.10 | +0.20 ±0.08 |
| **any diamond below the jacks** | **+0.30 ±0.12** | **+0.31 ±0.10** | **+0.07 ±0.04** | **+0.30 ±0.12** | **+0.25 ±0.10** |

Confirmed with the built code, all of v22 included, against the same AI with the
old bury (1,020 fresh deals each): +0.27 ±0.12 at its own table, +0.07 ±0.05
against beginners.

The last two are nearly level (the difference is clear only against beginners,
+0.02 ±0.02); the last is the easiest to teach. So with that hand the AI
buries A♦ + K♣. Jacks and queens are swapped only for truly equal ones, and
the J♦ never. Whether to bury trump at all is unchanged.

**The chop count** is taken as if the lowest of them had been buried. Counting
the cards really kept (the K♦, 9♦ and 8♦ count 1 less than the A♦ and 10♦)
never helped, and cost 0.06 ±0.03 against beginners.

**Tested after it and not kept** (2026-12-31, from tournament hand 34, where the
AI chopped, buried A♦ + K♣, then lost a rich trick it had trumped with the K♦).
The picker, about to win a trick of 10+ points with the K♦, 9♦ or 8♦ with
someone still to play, uses a higher trump. Against v23, 3,000 deals an
opponent (seeds 21000000 to 21002999), 95% intervals:

| Instead of the low diamond | v23 | noisy | beginner | cur@70 | v7 |
|---|---|---|---|---|---|
| Lowest queen or better, going alone | −0.07 ±0.18 | −0.11 ±0.17 | **−0.38 ±0.08** | −0.07 ±0.18 | **−0.34 ±0.17** |
| Lowest jack or better, going alone | +0.16 ±0.16 | +0.13 ±0.15 | **−0.27 ±0.06** | +0.16 ±0.16 | −0.08 ±0.15 |
| Lowest queen or better, only when no A♦ or 10♦ is out | +0.04 ±0.07 | +0.06 ±0.07 | **−0.07 ±0.03** | +0.05 ±0.07 | −0.03 ±0.07 |

## Do defenders work together? (v24, 2026-12-31)

From players: "the AI is selfish". Measured in 48,000 stand-alone hands, a
play given to the whole defending (or picking) side against the same play
given to each member alone. The whole side using a play was worth no more
than its members' gains added up, for all 11 plays tried, so one-seat duels
do not hide teamwork. Never taking a friend's trick costs defenders 11.2
±1.1 points a player per 80 hands.

One bug found: `KeepTopTrump` asks `isWinnerSafe`, which is false when only
friends are left to play, or nobody is and the winner is a fail card, so a
defender still throws a queen or the 7♦ on a trick their side already has.

| Candidate (points a game) | cur | noisy | beginner | cur@70 | v7 |
|---|---|---|---|---|---|
| Keep the top trump then too (2,400 deals) | +0.09 ±0.03 | +0.07 ±0.03 | +0.01 ±0.01 | +0.09 ±0.03 | +0.12 ±0.03 |
| On top of it: a defender gives 10+ points to a friend winning with a queen or better, sure or not (3,000) | +0.05 ±0.02 | +0.06 ±0.02 | +0.08 ±0.03 | +0.06 ±0.02 | −0.00 ±0.01 |
| On top of it: a defender doesn't lead a fail ace when the picker is last (3,000) | +0.03 ±0.05 | +0.03 ±0.04 | +0.00 ±0.04 | +0.03 ±0.05 | +0.12 ±0.04 |
| Both, on top of it (3,000) | +0.08 ±0.05 | +0.09 ±0.05 | +0.08 ±0.05 | +0.09 ±0.05 | +0.12 ±0.05 |

Points to a strong friend was found without v22's guard, so it could go to
the likelier hidden partner. Built with it (never over 70%, nor 20 points
likelier than the other), and all three duelled together as built, against
v23 (3,000 fresh deals an opponent; the duel's player and the built AI chose
every card alike in 1,500 games):

| | cur | noisy | beginner | cur@70 | v7 |
|---|---|---|---|---|---|
| v24 without the ace rule | +0.085 ±0.026 | +0.095 ±0.028 | +0.002 ±0.017 | +0.079 ±0.026 | +0.113 ±0.031 |
| **v24** | +0.155 ±0.053 | +0.158 ±0.054 | +0.031 ±0.045 | +0.157 ±0.052 | +0.279 ±0.054 |

## Two fixes from player reports (v22, 2026-12-30)

**Schmear to a likely friend.** A tournament player found the bots schmear
poorly to friends who are winning. Until now a defender gave points only to a
friend at most 30% likely to be the hidden partner; but before anything has
been shown each of the other two is at 39%, so early tricks often got nothing.
Points a game against v21 by limit (1,050 deals, four seats each, 95%
intervals; `know` is defenders told who their friends are):

| Limit | v21 | noisy | beginner | v7 | know |
|---|---|---|---|---|---|
| 50% | +0.02 ±0.02 | +0.02 ±0.02 | +0.01 ±0.02 | 0.00 ±0.01 | +0.02 ±0.01 |
| 60% | +0.06 ±0.04 | +0.05 ±0.04 | +0.02 ±0.03 | +0.01 ±0.03 | +0.06 ±0.04 |
| **70%** | **+0.09 ±0.05** | **+0.09 ±0.05** | +0.03 ±0.03 | +0.01 ±0.04 | **+0.10 ±0.05** |
| none | +0.10 ±0.05 | +0.11 ±0.05 | +0.10 ±0.05 | +0.01 ±0.04 | +0.12 ±0.05 |

70% keeps nearly all of it, and still refuses the case that started the rule:
points to someone 85% likely to be the partner. When a friend it relies on is
over 30%, a defender keeps its queens and better back (without that the build
gave the Q♣ away), and the hint says the friend might be the partner.

**Open with another jack.** Players dislike a picker who is secretly alone
opening with the J♦: it tells the table. The AI did so in 34% of such first
leads, two thirds of them holding another jack. Now, on the first trick only,
it leads its lowest other jack. Alone this is level (−0.02 ±0.06 against v21);
doing it on every trick, or with a low trump, loses about 0.45 to beginners
and v7, as in v15.

That build (70% limit) gained +0.12 ±0.08 against v21 and lost to nobody, but
it gave aces and tens to the *likelier* partner in 47% of such sure tricks.

**The maintainer's rules (2026-12-30).** A defender never schmears to the
picker, a known partner, or the likelier partner once the guess is reasonable
(20 points of percent likelier than the other); the secret partner always
schmears to the picker's sure trick; a picker who can't win schmears to a
likely partner (60%+). `test/schmear_conduct.test.dart` checks them on 1,200
whole hands; another 20,000 were clean. One exception is allowed: when every
cheaper card is a jack or the K♦, the AI may keep the trump and lose the ace or
ten. That is 0.5% of a defender's choices while the picker is winning (132 of
27,584). Always giving up the trump instead cost beginners' tables 0.14 ±0.07.

The version in the code, against v21 (2,100 fresh deals, 95% intervals):

| Version | v21 | noisy | beginner | v7 | know |
|---|---|---|---|---|---|
| the rules | −0.01 ±0.04 | +0.03 ±0.04 | **−0.07 ±0.04** | −0.02 ±0.02 | −0.01 ±0.04 |
| **the rules, opening with another jack (built)** | **+0.11 ±0.08** | **+0.12 ±0.08** | **−0.10 ±0.05** | 0.00 ±0.08 | +0.06 ±0.07 |

It loses to beginners, so by the panel rule it does not ship unless the
maintainer decides the conduct is worth it. In smaller duels, refusing the
likelier partner on any difference at all (51% against 49%) was most of the
loss; the 20-point gap won back some.

**How people show the partner.** 690 archived hands, but only 239 different deals
gave a usable guess, and one player, often replaying the same one-hand deal,
made most of the plays. So these are one person's habits more than people's. How many times likelier each sign is from the
partner than from a defender: leads trump ×7 (we assumed 20); leads fail ×0.15;
beats the picker ×0.5 to 0.6; schmears the picker ×1.7 to 2.7. `PartnerReader`'s
new defaults come from these. Prediction error (log loss, old to new): our AI
0.315 to 0.301, beginners 0.826 to 0.672. For people it is not proven: 0.470 to
0.445, a change of −0.025 (95% interval −0.065 to +0.014 by deal), and −0.008
(−0.056 to +0.044) without the busiest player's own games.

*Corrected 2026-12-31:* an earlier note said people who pick secretly hold the
J♦ in 40% of hands. That left out chops and hands where the partner showed the
J♦ first, and counted replays. Of all 411 human picks it is 22% ±4%; without the
busiest player, 10 of 67 (15%). Our AI: 13% of 4,000 hands.

Better odds did not make better play everywhere, so the AI uses both: the new
odds decide whom to schmear to and are the ones people see; the old ones
(`PartnerReader.forNetwork`) still decide when a player is treated as the
partner (90%), and feed `AiKind.strongest`, whose network was trained on them.
`AiKind.strongest` does not follow these schmearing rules.

**What a schmear is worth.** 28,000 hands, 124,417 choices between an ace or
ten and a cheaper card, each played out both ways with the real cards
(`schmine.dart`), when the trick is sure:

| Giving to | Points a hand |
|---|---|
| defender → the picker | −0.34 ±0.02 |
| defender → the known partner | −0.20 ±0.03 |
| defender → a known friend | **+0.84 ±0.05** |
| defender → the likelier partner (81% really were) | +0.15 ±0.07 |
| partner → the picker | +0.16 ±0.02 |
| partner → a defender | −0.37 ±0.03 |
| picker → a 60%+ partner | +0.16 ±0.12 |

A wrong guess costs 0.20 and a missed friend 0.84, so giving pays from about
one chance in five of a friend. (Measured with the old partner odds, which at
50–69% were right 77% of the time and at 80–89% only 63%.)

Scripts and results: `~/ml/timid/`.

## Borderline chops, checked again (2026-12-31; no change)

A player's report (2026-12-30): dealt Q♠ Q♥ J♥ 9♦ A♣ 9♥ in first seat, they
picked, buried A♣ and 9♥, chopped at 31 with Q♠ Q♥ J♥ A♦ 9♦ 8♦, and lost. The
AI would have done the same. Over 28,000 random deals with our AI in every seat,
picking was right (+1.35 against +0.20 for passing) and that chop was wrong
(−1.59 against +1.49). Against three beginner bots it is the other way round:
+16.36 against +2.08, over 15,000 deals.

70,000 chop choices at counts 27 to 36, played both ways with the same bury:

- **The cutoffs are right.** With our AI in every seat the gain from chopping
  crosses zero about where each seat's cutoff is (first seat: −2.70 at 30,
  −0.54 ±0.91 at 31, +2.89 at 32). Against beginner bots chopping gains 4 to 17
  at every count.
- **So are the card values.** Refitted to the chops, they come out close to the
  count's. On held-out choices the best refit gained +0.10 ±0.07 a choice with
  our AI and lost 0.54 ±0.03 with beginner bots.
- Hands at the cutoff without the Q♣ or 7♦ are no worse as a group (+0.36
  ±1.25).

The beginner bot almost never beats a lone picker here, which a real beginner
surely sometimes does, so it may overstate what a bold chop earns.

## Fast rules for people (2026-12-26; the AI is unchanged)

Players found the count too much for a first lesson, so the core training
path teaches rules that only count trumps (`FastRules`):

- **Pick** with 4 trumps first or second, 3 third or as the dealer. Leave
  out the J♦; holding it, pick with 5 others, or 3 as the dealer.
- **Go alone** (chop with the six kept, or steal with the six dealt) only
  when all six are trump and one is the Q♣.

Compared with the AI's count on all 230,230 hands from every seat. This is
agreement with the count, not a duel, so it says nothing about points lost:

| Rule says yes | The count agrees | Of the count's yeses, found |
|---|---|---|
| Pick | 98% | 84% |
| Chop (any six cards without the J♦) | 98% | 22% |
| Steal (v20) | 79% | 58% |

So the rules are safe but cautious, mostly missing three strong trumps in an
early seat, two in a late one, and chops with five trumps. The lessons ask
only hands where the rule and the count agree; the rest belong to the
advanced lessons.
