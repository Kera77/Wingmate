#!/usr/bin/env bash
# Local Dev build (spec U-13, U-15): builds the Debug app (own bundle id, own permissions and settings) and runs it.
# Usage: ./scripts/dev.sh         in its own window, the installed Wingmate stays in the notch
#        ./scripts/dev.sh copy    like the first, with the installed Wingmate's settings copied over first
#        ./scripts/dev.sh notch   in the real notch, in place of the installed Wingmate
#        ./scripts/dev.sh stop    quit it, the installed Wingmate runs
set -euo pipefail
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
cd "$(dirname "$0")/.."
# One visible place for every checkout: macOS permissions are given to it once and stay (spec U-35).
APP="$HOME/Applications/Wingmate Dev.app"
BUILT="build/dev/DerivedData/Build/Products/Debug/Wingmate.app"
# Every Dev copy, also one macOS started from the build folder (e.g. "Quit & Reopen" after a permission).
DEV_PROCS="^($APP|$PWD/build/dev/.*\.app)/Contents/MacOS/Wingmate"
# The checkout the installed Dev app was built from, if that is another one and it runs (spec U-31).
other_checkout() {
  pgrep -f "^$APP/Contents/MacOS/Wingmate" >/dev/null || return 0
  local from
  from=$(defaults read "$APP/Contents/Info" WingmateDevCheckout 2>/dev/null || true)
  [[ "$from" == "$PWD" ]] || echo "${from:-an unknown folder}"
}
# Opening the installed app while it runs makes it show its Settings window: only when it is not running (spec U-20).
open_installed() {
  pgrep -f "^/Applications/Wingmate.app/Contents/MacOS/Wingmate" >/dev/null || open "$@" /Applications/Wingmate.app 2>/dev/null || true
}
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

other=$(other_checkout)
if [[ -n "$other" ]]; then
  echo "DEV BUSY: another agent's Dev app runs from $other; ask the owner before taking it over"
  exit 1
fi
if [[ "${1:-}" == "stop" ]]; then
  pkill -f "$DEV_PROCS" 2>/dev/null || true
  open_installed
  echo "DEV stopped, installed Wingmate running"
  exit 0
fi
mkdir -p build/dev
if ! mkdir build/dev/.building 2>/dev/null; then
  if kill -0 "$(cat build/dev/.building/pid 2>/dev/null)" 2>/dev/null; then
    echo "DEV BUSY: another dev.sh is building in this checkout"
    exit 1
  fi
  mkdir -p build/dev/.building
fi
echo $$ > build/dev/.building/pid
trap 'rm -f build/dev/.building/pid; rmdir build/dev/.building 2>/dev/null' EXIT
MODE="window"
if [[ "${1:-}" == "notch" ]]; then
  MODE="notch"
elif [[ -n "${1:-}" && "${1:-}" != "copy" ]]; then
  echo "DEV FAILED: unknown argument '$1' (use copy, notch or stop)"
  exit 1
fi

# A stable identity keeps macOS permissions across rebuilds; ad-hoc signing would lose them each time.
IDENTITY="${DEV_SIGNING_IDENTITY:-$(security find-identity -v -p codesigning | awk -F'"' 'NR==1 && NF>1 {print $2}')}"
[[ -n "$IDENTITY" ]] || { echo "DEV FAILED: no code signing identity in the keychain"; exit 1; }

xcodegen generate > /dev/null
log="${TMPDIR:-/tmp}/wingmate-dev.log"
if ! xcodebuild build -project Wingmate.xcodeproj -scheme Wingmate -configuration Debug \
     -derivedDataPath build/dev/DerivedData CODE_SIGN_IDENTITY="$IDENTITY" > "$log" 2>&1; then
  grep -E "error:" "$log" | sort -u | head -20
  echo "DEV FAILED: build (log: $log)"
  exit 1
fi

# Two apps cannot hold the notch: only the notch mode quits the installed one.
[[ "$MODE" == "notch" ]] && { osascript -e 'quit app id "com.peterkereki.Wingmate"' 2>/dev/null || true; }
pkill -f "$DEV_PROCS" 2>/dev/null || true
sleep 1
# The copies earlier versions of this script left in the build folder would only confuse macOS.
"$LSREGISTER" -u "$PWD/build/dev/Wingmate Dev.app" 2>/dev/null || true
rm -rf "$APP" build/dev/Wingmate.app "build/dev/Wingmate Dev.app"
mkdir -p "$HOME/Applications"

if [[ "${1:-}" == "copy" ]]; then
  # The whole settings domain is replaced; only the Dev window's own place is kept (spec U-13).
  frame_key="NSWindow Frame WingmateDevNotchWindow"
  frame=$(defaults read com.peterkereki.Wingmate.debug "$frame_key" 2>/dev/null || true)
  defaults export com.peterkereki.Wingmate - | defaults import com.peterkereki.Wingmate.debug -
  [[ -n "$frame" ]] && defaults write com.peterkereki.Wingmate.debug "$frame_key" -string "$frame"
  echo "DEV settings copied from the installed Wingmate"
fi
ditto "$BUILT" "$APP"
# Its own name in System Settings' permission lists (Full Disk Access…), next to the installed Wingmate.
plutil -replace CFBundleName -string "Wingmate Dev" "$APP/Contents/Info.plist"
plutil -replace CFBundleDisplayName -string "Wingmate Dev" "$APP/Contents/Info.plist"
plutil -replace WingmateDevCheckout -string "$PWD" "$APP/Contents/Info.plist"
printf '"CFBundleDisplayName" = "Wingmate Dev";\n"CFBundleName" = "Wingmate Dev";\n' \
  > "$APP/Contents/Resources/en.lproj/InfoPlist.strings"
codesign --force --sign "$IDENTITY" --preserve-metadata=identifier,entitlements,requirements,flags,runtime "$APP" 2>/dev/null \
  || { echo "DEV FAILED: re-signing $APP"; exit 1; }
# Only this copy is known to macOS, so a relaunch never starts the build folder's older one.
"$LSREGISTER" -u "$BUILT" 2>/dev/null || true
"$LSREGISTER" -f "$APP" 2>/dev/null || true
if [[ "$MODE" == "notch" ]]; then
  open "$APP" --args -WingmateDevNotch YES
else
  # Opens on the Space of the Claude app, where the change is being worked on (spec U-24).
  if osascript -e 'tell application id "com.anthropic.claudefordesktop" to activate' 2>/dev/null; then sleep 0.8; fi
  open "$APP"
  # The installed Wingmate keeps the notch while the Dev build runs in its window.
  open_installed -g
fi
echo "DEV running $(defaults read "$APP/Contents/Info" CFBundleShortVersionString) in the $MODE ($APP)"
