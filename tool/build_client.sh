#!/usr/bin/env bash
# Builds the terminal client as a single native program for THIS operating
# system, ready to send to a friend. Run it once on each OS you need
# (macOS, Windows, Linux). Output goes to build/ (git-ignored).
#
#   ./tool/build_client.sh
#   ./build/sheephead-macos-arm64 --server https://api.sheephead.club --join ABCD
set -euo pipefail

cd "$(dirname "$0")/.."
dart pub get

os="$(uname -s | tr '[:upper:]' '[:lower:]')"
case "$os" in
  darwin) os="macos" ;;
  mingw*|msys*|cygwin*) os="windows" ;;
esac
arch="$(uname -m)"
case "$arch" in
  x86_64|amd64) arch="x64" ;;
  aarch64) arch="arm64" ;;
esac
ext=""
[ "$os" = "windows" ] && ext=".exe"

mkdir -p build
out="build/sheephead-$os-$arch$ext"
dart compile exe packages/sheephead_cli/bin/sheephead.dart -o "$out"
echo
echo "Built $out"
echo "Friends run: $out --server https://api.sheephead.club --join <CODE> --name <NAME>"
