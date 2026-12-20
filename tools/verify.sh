#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
moon fmt --check
moon test --target wasm-gc
moon test --target js
moon build --target js --release
node tools/check.mjs
node tools/build-web.mjs
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
printf '\377' > "$out/bad.srt"
for bad in "$out/bad.srt" README.md; do
  if node srtpairpath.mjs --markers "$bad" examples/harbor.en.srt > "$out/sheet" 2> "$out/log"; then
    echo "Expected bad data to fail"; exit 1
  fi
  test ! -s "$out/sheet" && test -s "$out/log" || exit 1
done
if [ "${1:-}" = "--browser" ]; then
  python3 tools/test_web.py
fi
