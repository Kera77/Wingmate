#!/bin/bash
# Tells Wingmate where a deploy is, for the Claude Code session's row (spec CS-16).
#   deploy-status.sh start <version> <test|public>
#   deploy-status.sh step <1-7> <name>
#   deploy-status.sh fail <first line of the error>
#   deploy-status.sh done
# One JSON event per line in ~/Library/Application Support/Wingmate/Deploys/<project>.jsonl;
# Wingmate reads it, so the deploy survives Wingmate's own restart. Never fails the release.
set -u

dir="$HOME/Library/Application Support/Wingmate/Deploys"
mkdir -p "$dir" || exit 0
root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
project=$(basename "$root")
file="$dir/$project.jsonl"
now=$(date +%s)
sha=$(git -C "$root" rev-parse HEAD 2>/dev/null || true)

# One line, at most 200 characters, safe inside a JSON string.
esc() { printf '%s' "$1" | head -n 1 | cut -c1-200 | tr -d '\000-\037' | sed 's/\\/\\\\/g; s/"/\\"/g'; }

case "${1:-}" in
start)
    version=$(esc "${2:-}")
    kind=$([ "${3:-test}" = "public" ] && echo public || echo test)
    repo=$(git -C "$root" remote get-url origin 2>/dev/null | sed -E 's#^(https://github.com/|git@github.com:)##; s#\.git$##')
    printf '{"cmd":"start","t":%s,"version":"%s","kind":"%s","folder":"%s","repo":"%s","sha":"%s"}\n' \
        "$now" "$version" "$kind" "$(esc "$root")" "$(esc "$repo")" "$sha" > "$file"
    ;;
step)
    n="${2:-}"
    case "$n" in [1-7]) ;; *) echo "step needs 1-7" >&2; exit 0 ;; esac
    printf '{"cmd":"step","t":%s,"n":%s,"name":"%s","sha":"%s"}\n' "$now" "$n" "$(esc "${3:-}")" "$sha" >> "$file"
    ;;
fail)
    printf '{"cmd":"fail","t":%s,"error":"%s","sha":"%s"}\n' "$now" "$(esc "${2:-Failed}")" "$sha" >> "$file"
    ;;
done)
    printf '{"cmd":"done","t":%s,"sha":"%s"}\n' "$now" "$sha" >> "$file"
    ;;
*)
    sed -n '3,6p' "$0" >&2
    exit 0
    ;;
esac

open -g "wingmate://claude-deploy?project=$(printf %s "$project" | sed 's/ /%20/g')" 2>/dev/null || true
exit 0
