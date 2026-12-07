#!/bin/sh
# Runs every check. Usage (from anywhere):  sh tests/run_tests.sh
set -e
here="$(cd "$(dirname "$0")/.." && pwd)"

echo "== rules"
cd "$here" && luajit tests/test_rules.lua

echo "== screen (inside a pretend KOReader folder, laid out like the Kindle's)"
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
mkdir -p "$root/fonts" "$root/plugins"
ln -s "$here/kindle/gazette.koplugin" "$root/plugins/gazette.koplugin"
# The sample edition, dated today, plus a Lua copy for the stand-in JSON reader.
mkdir -p "$root/data/gazette"
python3 -I "$here/tests/make_fixture.py" "$here/paper/sample-edition.json" "$root/data/gazette/sample.json" "$root/edition_fixture.lua"
touch "$root/fonts/NotoSerif-Regular.ttf" "$root/fonts/NotoSerif-Italic.ttf" "$root/fonts/DroidSansMono.ttf"
cd "$root" && luajit "$here/tests/test_screen.lua"

echo "== syntax"
for f in "$here"/kindle/gazette.koplugin/*.lua; do luajit -bl "$f" > /dev/null; done
echo "all files read cleanly"
