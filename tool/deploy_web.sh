#!/usr/bin/env bash
# Builds the web app and uploads it to Cloudflare.
#
#   ./tool/deploy_web.sh            # a preview URL; the live site is untouched
#   ./tool/deploy_web.sh --prod     # the live site
#
# One-time: `npx wrangler@4 login`. The very first deploy must be --prod: a
# preview needs a site to be a preview of.
set -euo pipefail
cd "$(dirname "$0")/../apps/sheephead_web"

case "${1:-}" in
  "") upload=(versions upload) ;;
  --prod) upload=(deploy) ;;
  *) echo "usage: $0 [--prod]" >&2; exit 2 ;;
esac

flutter pub get
flutter analyze
flutter test
../../tool/build_web.sh --dart-define=API="${API:-https://api.sheephead.club}" \
  --dart-define=NEW_HOME=https://sheephead.club \
  --dart-define=BUILD="$(git rev-parse --short HEAD)$(git diff --quiet HEAD || echo -dirty)"
node ../../tool/check_offline.mjs
npx --yes wrangler@4 "${upload[@]}"
