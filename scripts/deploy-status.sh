#!/bin/bash
# Tells Wingmate where a deploy is, for the Claude Code session's row and the usage ring
# (spec CS-16, CS-24). Any project, its own steps. Wingmate installs a copy as
# ~/Library/Application Support/Wingmate/bin/wingmate-deploy (spec CS-25).
#   wingmate-deploy start "<title>" ["<step>" ...] [--agent claude|codex]
#   wingmate-deploy step <n> ["<name>"] [--ci]     (or: step "<name>" [--ci], the next step)
#   wingmate-deploy fail "<first line of the error>"
#   wingmate-deploy done
# --ci: Wingmate follows the commit's GitHub Actions runs during this step.
# One JSON event per line in ~/Library/Application Support/Wingmate/Deploys/<project>.jsonl;
# Wingmate reads it, so the deploy survives Wingmate's own restart. Never fails the caller.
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

command="${1:-}"
[ $# -gt 0 ] && shift
agent=""
ci=false
args=()
while [ $# -gt 0 ]; do
    case "$1" in
    --agent) agent="${2:-}"; shift ;;
    --ci) ci=true ;;
    *) args+=("$1") ;;
    esac
    shift
done
set -- ${args[@]+"${args[@]}"}

case "$command" in
start)
    title="${1:-Deploy}"
    [ $# -gt 0 ] && shift
    # The old form: start <version> <test|public> (spec CS-25).
    if [ $# -eq 1 ] && { [ "$1" = "test" ] || [ "$1" = "public" ]; }; then
        title="Deploy $title ($1)"
        set -- "Checks" "Version bump" "Preflight" "Push and tag" "CI and release build" "Install" "Verify"
    fi
    if [ -z "$agent" ]; then
        if [ -n "${CLAUDECODE:-}" ]; then agent=claude
        elif env | grep -q '^CODEX_'; then agent=codex
        fi
    fi
    steps=""
    for step in "$@"; do steps="$steps${steps:+,}\"$(esc "$step")\""; done
    repo=$(git -C "$root" remote get-url origin 2>/dev/null | sed -E 's#^(https://github.com/|git@github.com:)##; s#\.git$##')
    printf '{"cmd":"start","t":%s,"title":"%s","steps":[%s],"agent":"%s","folder":"%s","repo":"%s","sha":"%s"}\n' \
        "$now" "$(esc "$title")" "$steps" "$(esc "$agent")" "$(esc "$root")" "$(esc "$repo")" "$sha" > "$file"
    ;;
step)
    number=""
    case "${1:-}" in ''|*[!0-9]*) ;; *) number="$1"; shift ;; esac
    printf '{"cmd":"step","t":%s,%s"name":"%s","ci":%s,"sha":"%s"}\n' \
        "$now" "${number:+\"n\":$number,}" "$(esc "${1:-}")" "$ci" "$sha" >> "$file"
    ;;
fail)
    printf '{"cmd":"fail","t":%s,"error":"%s","sha":"%s"}\n' "$now" "$(esc "${1:-Failed}")" "$sha" >> "$file"
    ;;
done)
    printf '{"cmd":"done","t":%s,"sha":"%s"}\n' "$now" "$sha" >> "$file"
    ;;
*)
    sed -n '5,9p' "$0" >&2
    exit 0
    ;;
esac

open -g "wingmate://claude-deploy?project=$(printf %s "$project" | sed 's/ /%20/g')" 2>/dev/null || true
exit 0
