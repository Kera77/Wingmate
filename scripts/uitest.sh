#!/usr/bin/env bash
# UI tests (spec U-25…U-28): builds the UITest app (the Debug app under its own bundle id and empty
# settings, -uiTesting fixed data) and runs WingmateUITests against its Dev window.
# Here it takes over the pointer and keyboard for a few minutes. Failure screenshots stay in the local
# build/uitest/Result.xcresult, never in the repository.
#
# Usage: ./scripts/uitest.sh          here; prints "UITEST passed=… failed=…"
#        ./scripts/uitest.sh github   the current commit on a GitHub Actions Mac
# Slow: only when the owner asks for it (spec U-28), never by itself or by a release.
set -uo pipefail
cd "$(dirname "$0")/.."

if [[ "${1:-}" == "github" ]]; then
  set -e
  SHA="$(git rev-parse HEAD)"
  git diff --quiet HEAD || { echo "UITEST FAILED: commit your changes first"; exit 2; }
  # The uitest branch is a scratch branch, like preflight: overwrite whatever is there.
  git push -q --force origin "HEAD:refs/heads/uitest"
  RUN=""
  for _ in $(seq 1 30); do
    RUN="$(gh run list --workflow "UI tests" --limit 5 --json databaseId,headSha \
      -q "[.[] | select(.headSha == \"$SHA\")][0].databaseId")"
    [[ -n "$RUN" ]] && break
    sleep 2
  done
  [[ -n "$RUN" ]] || { echo "UITEST FAILED: no run for $SHA"; exit 2; }
  if [[ "$(gh run view "$RUN" --json status -q .status)" == "completed" ]]; then
    gh run rerun "$RUN" > /dev/null
    sleep 5
  fi
  gh run watch "$RUN" --interval 15 > /dev/null 2>&1 || true
  LOG="$(gh run view "$RUN" --log 2>/dev/null | cut -f3- | cut -d' ' -f2-)"
  RESULT="$(grep -oE "UITEST_RESULT sha=$SHA passed=[0-9]+ failed=[0-9]+ status=[0-9]+" <<< "$LOG" | tail -1 || true)"
  if [[ "$RESULT" == *" failed=0 status=0" ]]; then
    echo "UITEST ${RESULT#UITEST_RESULT sha=$SHA }"
    exit 0
  fi
  grep -E "error:|failed|XCTAssert" <<< "$LOG" | grep -v UITEST_RESULT | sort -u | head -40 || true
  echo "UITEST FAILED: ${RESULT:-no result line (setup problem?)} (gh run view $RUN --log)"
  exit 1
fi

# GitHub's runner picks its Xcode with setup-xcode; here the one in /Applications.
[[ -n "${CI:-}" ]] || export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
out=build/uitest
mkdir -p "$out"
rm -rf "$out/Result.xcresult"
# A stable identity keeps the test runner's Accessibility permission across runs; none on GitHub.
IDENTITY="${UITEST_SIGNING_IDENTITY:-$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' 'NR==1 && NF>1 {print $2}')}"
xcodegen generate > /dev/null
xcodebuild test -project Wingmate.xcodeproj -scheme WingmateUITests -destination 'platform=macOS' \
  -derivedDataPath "$out/DerivedData" -resultBundlePath "$out/Result.xcresult" \
  CODE_SIGN_IDENTITY="${IDENTITY:--}" > "$out/test.log" 2>&1
status=$?
# Left registered, the test app could take wingmate:// links from the installed Wingmate.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
  -u "$out/DerivedData/Build/Products/UITest/Wingmate.app" 2>/dev/null
passed=$(grep -cE "^Test Case .* passed" "$out/test.log")
failed=$(grep -cE "^Test Case .* failed" "$out/test.log")
grep -E "error:|: error|XCTAssert|failed \(" "$out/test.log" | sort -u | head -40
(( status == 0 || failed > 0 )) || echo "build or setup failed (log: $out/test.log)"
echo "UITEST passed=$passed failed=$failed"
[[ -n "${CI:-}" ]] && echo "UITEST_RESULT sha=${GITHUB_SHA:-} passed=$passed failed=$failed status=$status"
exit $status
