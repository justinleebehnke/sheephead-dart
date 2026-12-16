#!/bin/bash
# Usage: duel.sh CANDIDATE CONTROL [DEALS]
# A duplicate-deal duel (see duplicate.dart) against each opponent type in
# PANEL: every deal is played with the candidate and with the control in
# each of the four seats, the same deals for every opponent. Prints the
# mean difference in points a game (candidate minus control) with its 95%
# confidence interval, from the spread across deals. A change is real when
# the interval leaves zero; keep it only if it loses to no opponent type.
# 4 processes. DEALS (default 3000) is 24,000 games per opponent.
#
#   PANEL   opponents (default: the robustness panel, see robust.sh)
#   SEED    first deal seed (default 900000); keep it fixed to compare
cd "$(dirname "$0")"
CAND=$1; CTL=$2; N=${3:-3000}; Q=$((N / 4))
PANEL=${PANEL:-"cur cur+noisy beginner cur@70 v7:ABCSGFOZYXV"}
printf "%-22s %9s %9s %7s\n" opponent diff "±95%" deals
for OPP in $PANEL; do
  for i in 0 1 2 3; do
    ./duplicate "$CAND" "$CTL" "$OPP" $Q $((${SEED:-900000} + i * Q)) > dd_$i.txt &
  done
  wait
  cat dd_?.txt | awk -v opp="$OPP" '
    { n++; s += $1; ss += $1 * $1 }
    END {
      m = s / n; sd = sqrt((ss - n * m * m) / (n - 1));
      printf "%-22s %+9.3f %9.3f %7d\n", opp, m, 1.96 * sd / sqrt(n), n
    }'
done
