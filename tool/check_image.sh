#!/usr/bin/env bash
# Builds the production Docker image, runs it, and plays against it over HTTP
# and WebSockets. Run before `fly deploy`.
set -euo pipefail
cd "$(dirname "$0")/.."

port="${PORT:-18080}"
docker build -t sheephead-api .
container="$(docker run -d --rm -p "127.0.0.1:$port:8080" sheephead-api)"
trap 'docker stop "$container" >/dev/null' EXIT

for _ in $(seq 1 50); do
  curl -s "http://127.0.0.1:$port/tables/PING" >/dev/null && break
  sleep 0.2
done

(cd packages/sheephead_acceptance &&
  SHEEPHEAD_SERVER="http://127.0.0.1:$port" dart test test/specs/deployed_server.test.dart)
echo "✓ The image serves games."
