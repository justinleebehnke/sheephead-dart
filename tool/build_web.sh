#!/usr/bin/env bash
# Builds the web app into apps/sheephead_web/build/web, with everything it
# needs to open again with no connection. Extra arguments go to flutter build.
set -euo pipefail
cd "$(dirname "$0")/../apps/sheephead_web"

# The drawing engine comes from our own site, not Google's, so it can be kept.
flutter build web --release --no-web-resources-cdn "$@"
dart run tool/make_offline.dart build/web
