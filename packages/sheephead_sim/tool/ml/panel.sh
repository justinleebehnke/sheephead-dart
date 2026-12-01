#!/bin/bash
# Usage: panel.sh CANDIDATE [GAMES_PER_CHUNK] -- the candidate and a v6 control
# against each panel opponent on the same seeds; 4 processes, 4 chunks each.
cd "$(dirname "$0")"
CAND=$1; N=${2:-1500}
PANEL=${PANEL:-"v6 v6nt v6t70 v6lowlead noisy net:weights_s2_a.json"}
printf "%-26s %8s %8s %8s\n" opponent cand ctl diff
for OPP in $PANEL; do
  [ "$OPP" = "$CAND" ] && continue
  for who in cand ctl; do
    P=$CAND; [ $who = ctl ] && P=${CTL:-v6}
    for i in 0 1 2 3; do ./match "$P" "$OPP" $N $((${SEED:-900000} + i*N)) > pm_${who}_$i.txt & done; wait
  done
  c=$(cat pm_cand_?.txt | awk '{s+=$1} END {print s/NR}'); k=$(cat pm_ctl_?.txt | awk '{s+=$1} END {print s/NR}')
  printf "%-26s %8.3f %8.3f %+8.3f\n" "$OPP" "$c" "$k" "$(echo "$c - $k" | bc -l)"
done
