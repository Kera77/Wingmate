#!/usr/bin/env bash
# Lint, build and test locally with Xcode (no sudo: DEVELOPER_DIR points at it).
# Usage: ./scripts/check.sh            prints "CHECK lint=… tests=…" and the findings
set -uo pipefail
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
cd "$(dirname "$0")/.."
# A worktree has its own build folder; two checks in one checkout take turns (spec U-29).
out="${TMPDIR:-/tmp}/wingmate-check"
[[ "$(git rev-parse --git-dir)" == "$(git rev-parse --git-common-dir)" ]] || out="$out-$(basename "$PWD")"
mkdir -p "$out"
for _ in $(seq 600); do
  if mkdir "$out/.lock" 2>/dev/null; then echo $$ > "$out/.lock/pid"; break; fi
  kill -0 "$(cat "$out/.lock/pid" 2>/dev/null)" 2>/dev/null || { rm -f "$out/.lock/pid"; rmdir "$out/.lock"; continue; }
  sleep 1
done
trap 'rm -f "$out/.lock/pid"; rmdir "$out/.lock" 2>/dev/null' EXIT
lint=pass
tests=pass
swiftlint --strict --quiet > "$out/lint.log" 2>&1 || lint=fail
python3 scripts/agents.py selftest >> "$out/lint.log" 2>&1 || { lint=fail; echo "error: scripts/agents.py selftest failed" >> "$out/lint.log"; }
xcodegen generate > /dev/null
xcodebuild test -project Wingmate.xcodeproj -scheme Wingmate -destination 'platform=macOS' \
  -derivedDataPath "$out/DerivedData" CODE_SIGNING_ALLOWED=NO > "$out/test.log" 2>&1 || tests=fail
# The test build has the app's bundle id: left registered, System Settings' Full Disk Access
# switch can end up on it instead of /Applications/Wingmate.app (notifications then denied).
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
  -u "$out/DerivedData/Build/Products/Debug/Wingmate.app" 2>/dev/null
# Tests make UserDefaults suites named "<Suite>-<UUID>" (e.g. "V045Tests-…"); remove their files,
# which otherwise pile up by thousands. Only names ending in a UUID, never an app's own file.
uuid='[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}'
find -E "$HOME/Library/Preferences" -maxdepth 1 -type f \
  -regex ".*/(WingmateTests|[A-Za-z]*Tests[A-Za-z-]*|V0[0-9]{2}[A-Za-z-]*)-$uuid\.plist" -delete 2>/dev/null
grep -E "(warning|error):" "$out/lint.log" | head -40
grep -E "error:|✘|Test run with|recorded an issue" "$out/test.log" | grep -v "linkd" | sort -u | head -40
echo "CHECK lint=$lint tests=$tests"
[[ "$lint" == pass && "$tests" == pass ]]
