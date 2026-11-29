# Card-play principles found by look-ahead

How these were found: one **look-ahead** AI plays against three copies of
the **principled** AI. Look-ahead samples the hidden cards many times, plays
each option out, and its imagined players act only on what is public to
them. A principle stays only if it **closes the gap**, i.e. lowers
look-ahead's average points a game. Where look-ahead's own preference is a
near-tie, the maintainer's rules decide.

Burying and stealing are still `guide`'s throughout. Picking is `guide`'s
plus the one J♦ filter below (principle 0).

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
| Defense: lead long through the picker, short when the picker plays last      | +0.15 |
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
