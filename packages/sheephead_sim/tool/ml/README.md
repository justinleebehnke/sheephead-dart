# ML and AI-study tools

Research tools behind `AiKind.strongest` (the s2_c network) and the v7
principles. Run by hand; not part of the gates (excluded from lints). Results
and evidence are written up in `AI_PRINCIPLES.md` at the repo root.

All Dart tools use only the engine. Compile them to native programs first,
into a working folder outside the repo (they write data files there):

```bash
mkdir -p ~/ml && cd ~/ml
for t in log label match duplicate duel disagree bench; do
  dart compile exe ~/sheephead/packages/sheephead_sim/tool/ml/$t.dart -o $t
done
cp ~/sheephead/packages/sheephead_sim/tool/ml/{*.py,*.sh} .
```

Python needs PyTorch (CPU) and NumPy, e.g. `pip3 install --target pylib torch numpy`,
then run scripts with `PYTHONPATH=pylib`.

**Memory: the machine has 15 GB.** Run one job at a time (labelling uses 4
processes; training keeps data as uint8). Never run the test suites alongside.

## The pieces

| File | What it does |
|---|---|
| `ml_common.dart` | The 280-feature encoder (identical to the engine's `PlayEncoder`) and a simple MLP loader. |
| `players.dart` | Named card-play policies for duels and playouts: `v6`, variants (`v6nt`, `v6t70`, `v6lowlead`, `noisy`), `net:PATH`, `v7:FLAGS` (see below); `cur` (the shipped AI rebuilt, with `-take`/`-keep`/`-bank`/`-second`/`-pickq` to switch off a recent change and `@N` to trust partner reads from N%), `beginner`, and a `+noisy` suffix (15% random cards). |
| `log.dart` | Logs v6's decisions as training data for the first (cloning) stage. |
| `train.py` | Stage 1: train the network to copy v6. |
| `label.dart` | Stage 2: for logged decisions, value every legal card by look-ahead (sampled deals consistent with what the player has seen, played out by policies). `label GAMES SEED OUT SAMPLES SELF POOL`. |
| `train2.py` | Stage 2 training on look-ahead values: `TAU LAM OUT THREADS`, env `PRE` (label file prefix) and `INIT` (starting weights). |
| `match.dart` | One candidate seat against three opponents: `match CAND OPP GAMES SEED`. |
| `panel.sh` | Candidate vs a v6 (or `CTL=...`) control on the same seeds, against each opponent in `PANEL`; 4 processes. The older duel: one seat, no interval. |
| `duplicate.dart`, `duel.sh` | **The duel** (since 2026-12-08): `duel.sh CAND CTL [DEALS]`. Each deal is played with the candidate and the control in all four seats; prints mean ± 95% interval per opponent in `PANEL` (default: the robustness panel). |
| `robust.sh` | `panel.sh` over the robustness panel (`cur`, `cur+noisy`, `beginner`, `cur@70`, `v7:…`). |
| `triage.dart` | Prints flagged review scenarios as readable situations with v11+ look-ahead values, for sorting by hand. |
| `disagree.dart` | Disagreement study: every seat plays the shipped rules AI; at each card decision the network is asked too; disagreements are valued by look-ahead and written as TSV. `disagree GAMES SEED OUT SAMPLES WEIGHTS [PLAYOUT_POLICY]`. |
| `analyze_dis.py`, `dig.py` | Group and rank disagreements by situation and v6/v7 principle. |
| `duel.dart`, `bench.dart` | Older duel and timing helpers. |
| `replay.dart` | Replays the daily-oracle seeds with any seat and opponent specs: `replay SEAT OPP FIRST COUNT`. |

## `v7:FLAGS` in players.dart

Each letter switches one principle on top of v6 (as duelled):

| Flag | Principle | Duel | In shipped v7 |
|---|---|---|---|
| A | `PickerLeadsJack` | +1.11 vs v6 | yes |
| B | `TrumpInForFriend` | +0.23 vs v6 | yes |
| C | `ShedFewestTrumpPoints` (replaces `KeepHighTrump`) | +0.15 vs v6 | yes |
| S | `ThrowCheapest(isStopperKept)` | +0.01 vs v7 | yes, for teaching |
| F | `LeadFriendsThrow` | −0.02 vs v7 | yes, for teaching |
| G | `DefenderTrumpsHigh` | +0.00 vs v7 | yes, for teaching |
| D | `PickerTrumpsWithJack` | −0.91 vs v6 | no |
| E | `CardNames(isShortSuitPreferred)` | +0.01 vs v6 | no |
| L | `PickerLeadsJack(isLowestTrumpLed)` | −2.53 vs v7 | no |
| W | `DefenderLeadsFail(isLowestLed)` | −0.20 vs v7 | no |
| T | `SafeSchmear(isTenFirst)` | −0.04 vs v7 | no |
| P | `PickerLeadsLoser` | −0.14 vs v7 | no |
| H | `HiddenPartnerCardReader` | −0.22 vs v7 | no |
| M | `PickerLetsLowTrickGo` | −0.72 vs v7 | no |
| N | `CoverFriend(isFailLeadOnly)` | −0.04 vs v7 | no |
| O | `DefenderLeadsLateTrump` | +0.14, +0.17 vs v7 | yes |
| Z | `SafeSchmear(isTrumpCounted)` | +0.004 vs v7 | yes, for teaching |
| Y | `CoverFriend(isTrumpCounted)` | +0.001 vs v7 | yes, for teaching |
| X | `LeadAceIntoBarePicker` | +0.000 vs v7 | yes, for teaching |
| V | `PickerCashesAcesWhenEnemiesOut` | +0.000 vs v7 | yes, for teaching |
| — `+aceN` | Bury: keeping a fail ace is worth N (v7 3; v8 12) | +0.92 at 12 vs v7 | yes (v8) |
| — `+payvoid` | `MakeThemPay`: trump with a jack or better when a player behind has shown out | +0.06, +0.04 vs v8 | yes (v9) |
| — `+pay`, `+payall`, `+payrich` | Make them pay always (picker / all) or on a 15+ trick | −0.25, −0.09, −0.23 vs v8 | no |
| — `+third9`, `+chop11`, `+last` | Third seat with J♦ picks from 9; chop from 11; last to choose always picks | −0.27, −4.44, +0.06 | no |
| K | `PickerLeadsJack(keptPartnerCard)`: a picker holding the J♦ keeps it hidden | −0.13 vs v7 | no |

The shipped v7 is `v7:ABCSGFOZYXV`; since the ace-keeping bury (2026-12-03, +0.92) every `v7:` player buries like v8, so `v7:ABCSGFOZYXV` is now v8; v9 (make them pay, shipped 2026-12-03) is `v7:ABCSGFOZYXV+payvoid`. `+aceN` sets what keeping a fail ace is worth in the bury (v8: 12). A `+last` suffix makes any player always pick when everyone before it passed (+0.06 vs v7: no effect, not kept).

## Typical runs

```bash
# Duel a candidate against shipped v7, 12,000 games:
CTL=v7:ABCSGFOZYXV PANEL="v7:ABCSGFOZYXV" ./panel.sh v7:ABCSGFOZYXVX 3000

# Disagreement study against shipped v7:
for i in 0 1 2 3; do ./disagree 2000 $((960000+i*10000)) d/dis_$i 40 weights.json v7:ABCSGFOZYXV & done; wait
python3 analyze_dis.py 30 d

# Ship new network weights into the engine:
python3 ~/sheephead/tool/export_network.py weights.json \
  ~/sheephead/packages/sheephead_engine/lib/src/ai/learned/strongest_network.g.dart
```

## Counterfactual mining (`mine.dart`, `mine_report.dart`)

For every decision the rules AI makes in a stand-alone hand, from every
seat, `mine` replays the hand once per other option (AI playing on) and
adds the gain to running totals per situation (role, position, who is
winning, trick, card kinds; pick margin by seat; bury by what it gives
up). Every alternative is counted, losses too, so a situation's mean is
an honest estimate across deals rather than hindsight. Equal cards are
skipped. About 0.4 s a deal (4 seats) per process.

    for i in 0 1 2 3; do setsid nohup ./mine $((2000000 + i*100000)) 100000 \
      mined/w$i.txt > mined/w$i.log 2>&1 < /dev/null & done
    ./mine_report mined/w*.txt [--z 3.5] [--min 300] [--grep pick]

Each file is rewritten every 200 deals, so the report works mid-run.
Intervals are optimistic (same-deal alternatives correlate; thousands of
situations tested), hence z 3.5: every line is a lead for `duel.sh`.
