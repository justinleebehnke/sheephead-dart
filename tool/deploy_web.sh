#!/usr/bin/env bash
# Builds the web app and uploads it to Netlify (play.sheephead.club).
#
#   ./tool/deploy_web.sh            # a draft deploy with a preview URL
#   ./tool/deploy_web.sh --prod     # the live site
#
# One-time: `npx netlify-cli login`, then `npx netlify-cli link` inside
# apps/sheephead_web to choose (or create) the Netlify site.
set -euo pipefail
cd "$(dirname "$0")/../apps/sheephead_web"

flutter pub get
flutter analyze
flutter test
flutter build web --release --dart-define=API="${API:-https://api.sheephead.club}" \
  --dart-define=BUILD="$(git rev-parse --short HEAD)$(git diff --quiet HEAD || echo -dirty)"
npx --yes netlify-cli deploy --dir build/web "$@"
