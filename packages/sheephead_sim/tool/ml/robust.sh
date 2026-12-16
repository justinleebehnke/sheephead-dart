#!/bin/bash
# Usage: robust.sh CANDIDATE CONTROL [GAMES_PER_CHUNK]
# The robustness panel: CANDIDATE against a CONTROL in the same seat on the
# same deals, facing three of each opponent type in ROBUST_PANEL:
#   cur          the shipped rules AI
#   cur+noisy    careless: a random legal card 15% of the time
#   beginner     simple habits (lead high trump, trump in high), reads nothing
#   cur@70       over-reader: trusts a partner read from 70%
#   v7:...       an older version (about v9), different habits
# Keep a change only if it does not lose to any of them.
cd "$(dirname "$0")"
PANEL=${ROBUST_PANEL:-"cur cur+noisy beginner cur@70 v7:ABCSGFOZYXV"} \
  CTL=$2 ./panel.sh "$1" "${3:-3000}"
