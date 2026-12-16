#!/usr/bin/env bash
# Every page of the app, against an earlier version: light and dark, English
# and Bangla, phone and desktop. Run it before a release, with the version
# that is out now:
#
#   GOLDEN_STORE=<store id> GOLDEN_TOKEN=<api token> tool/golden_check.sh v3.2.0
#
# Both versions get the same answers, read once from the server at
# localhost:3000 (the local test database, never production), or the one in
# GOLDEN_API. It lists the pages that look different; their images are in
# test/screens/failures.
set -uo pipefail
ref=${1:?the version to compare with, such as v3.2.0}
: "${GOLDEN_STORE:?a store id in the local database}" "${GOLDEN_TOKEN:?an API token for it}"
curl -sf -o /dev/null -H "Authorization: Bearer $GOLDEN_TOKEN" -H "X-Store-Id: $GOLDEN_STORE" "${GOLDEN_API:=http://localhost:3000/api/mobile/v1}/stores/current" ||
  { echo "The local server does not answer for that store and token."; exit 1; }
cd "$(dirname "$0")/.."
here=$PWD
base=$here/.claude/worktrees/golden-base
suite=test/screens/all_pages_golden_test.dart
answers=$here/test/screens/goldens/answers.json
command -v cygpath >/dev/null && answers=$(cygpath -m "$answers")
export GOLDEN_ANSWERS=$answers GOLDEN_API

rm -rf test/screens/goldens/pages test/screens/failures "$answers"
mkdir -p test/screens/goldens
[ -e "$base" ] || git worktree add -q --detach "$base" "$ref"
git -C "$base" checkout -qf --detach "$ref"
# The old version's code under this version's test.
cp test/screens/harness.dart "$suite" "$base/test/screens/"
cp dart_test.yaml "$base/"
mkdir -p "$base/.dart_tool" && cp .dart_tool/package_config.json .dart_tool/package_graph.json "$base/.dart_tool/"
rm -rf "$base/test/screens/goldens"

echo "Reading the server's answers"
(cd "$base" && flutter test --no-pub --run-skipped --update-goldens --timeout none "$suite" --plain-name "every page, light_en" >/dev/null 2>&1) || true
echo "Pages of $ref"
(cd "$base" && flutter test --no-pub --run-skipped --update-goldens --timeout none "$suite" 2>&1 | tr '\r' '\n' | grep -a " pages, \|BROKEN\|Error") || true
cp -r "$base/test/screens/goldens/pages" test/screens/goldens/
echo "This version against them"
flutter test --no-pub --run-skipped --timeout none "$suite" 2>&1 | tr '\r' '\n' | grep -a " pages, \|^  \(BROKEN\|changed\|new\) \|Error:"
