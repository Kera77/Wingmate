#!/usr/bin/env bash
# The whole release after the release commit: preflight, push, tag, CI and release build, install,
# check that it keeps running. Reports each step to Wingmate and prints one result line.
# Run it only after the owner has approved the deploy. If it stops, fix the cause and run it again:
# a version that is already tagged continues with the builds.
#
# Usage: ./scripts/release.sh X.Y.Z [--no-install]   (--no-install: publish only, leave this Mac's app alone)
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:?usage: release.sh X.Y.Z}"
TAG="v$VERSION"
SHA="$(git rev-parse HEAD)"
APP=/Applications/Wingmate.app

status() { ./scripts/deploy-status.sh "$@"; }
fail() { status fail "$1"; echo "RELEASE FAILED: $1"; exit 1; }
installed() { plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist" 2>/dev/null || true; }

# True when every job that did not pass was left by the runners (or only waited for such a CI run).
runner_only() {
  gh run view "$1" --json jobs -q '[.jobs[] | select(.conclusion != "success" and .conclusion != "skipped")
    | select(.conclusion != "cancelled" and .name != "Wait for CI")] | length == 0' 2>/dev/null | grep -qx true
}

# Waits for this commit's run of a workflow; a job cancelled by the runners is started again.
wait_for() {
  local run="" state reruns=0
  for _ in $(seq 1 540); do
    [[ -n "$run" ]] || run="$(gh run list --workflow "$1" --commit "$SHA" --event push --limit 1 \
      --json databaseId -q '.[0].databaseId' 2>/dev/null || true)"
    state=""
    [[ -z "$run" ]] || state="$(gh run view "$run" --json status,conclusion -q '.status + " " + .conclusion' 2>/dev/null || true)"
    case "$state" in
      "completed success") return 0 ;;
      "completed cancelled"|"completed failure")
        # A job no runner took ends "cancelled", and the run "failure" when another job passed; the release's
        # "Wait for CI" job fails with that CI. Real failures stop the release.
        [[ "$state" == "completed cancelled" ]] || runner_only "$run" || fail "$1: failure (gh run view $run --log-failed)"
        (( reruns < 2 )) || fail "$1 was cancelled three times (run $run)"
        reruns=$((reruns + 1))
        gh run rerun "$run" --failed > /dev/null 2>&1 || true ;;
      "completed "*) fail "$1: ${state#completed } (gh run view $run --log-failed)" ;;
    esac
    sleep 20
  done
  fail "$1 did not finish in three hours"
}

[[ "$(git branch --show-current)" == main ]] || fail "not on main"
[[ -z "$(git status --porcelain --untracked-files=no)" ]] || fail "commit your changes first"
grep -qE "MARKETING_VERSION: \"?$VERSION\"?$" project.yml || fail "project.yml is not at $VERSION"

TAGGED="$(git ls-remote origin "refs/tags/$TAG" | cut -f1)"
if [[ -z "$TAGGED" ]]; then
  status step 3 "Preflight"
  OUT="$(./scripts/preflight.sh 2>&1)" || { tail -40 <<< "$OUT"; fail "preflight"; }
  status step 4 "Push and tag"
  [[ "$(git rev-parse HEAD)" == "$SHA" ]] || fail "HEAD moved during preflight (another session?)"
  git push -q origin "$SHA:refs/heads/main" || fail "push to main refused"
  git tag -f "$TAG" "$SHA" > /dev/null
  git push -q origin "refs/tags/$TAG" || fail "tag push refused"
elif [[ "$TAGGED" != "$SHA" ]]; then
  fail "$TAG is already on another commit"
fi

status step 5 "CI and release build" --ci
wait_for CI
wait_for Release

if [[ "${2:-}" == --no-install ]]; then
  status "done"
  echo "RELEASE ok: $VERSION published, not installed"
  exit 0
fi

status step 6 "Install"
MARK="$(mktemp)"
trap 'rm -f "$MARK"' EXIT
osascript -e 'quit app "Wingmate"' > /dev/null 2>&1 || true
sleep 2
open "$APP" || true
for _ in $(seq 1 24); do
  [[ "$(installed)" != "$VERSION" ]] || break
  sleep 5
done
[[ "$(installed)" == "$VERSION" ]] || ./scripts/install.sh "$TAG" > /dev/null || fail "install"

status step 7 "Verify"
sleep 30
pgrep -x Wingmate > /dev/null || fail "Wingmate is not running"
CRASH="$(find "$HOME/Library/Logs/DiagnosticReports" -name 'Wingmate-*.ips' -newer "$MARK" 2>/dev/null | head -1 || true)"
[[ -z "$CRASH" ]] || fail "crash report: $CRASH"
status "done"
echo "RELEASE ok: $(installed) installed and running"
