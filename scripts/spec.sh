#!/usr/bin/env bash
# Looks things up in docs/SPEC.md without reading long rows (the version history is left out).
#   ./scripts/spec.sh N-36 D-41      the full rows
#   ./scripts/spec.sh next N         the next free number
#   ./scripts/spec.sh <regex> [max]  matching rows, shortened (default 25)
set -euo pipefail
cd "$(dirname "$0")/.."
exec python3 -I - "$@" <<'PY'
import re, sys

args = sys.argv[1:]
if not args:
    sys.exit("usage: spec.sh <ID>... | next <PREFIX> | <regex> [max]")
text = open("docs/SPEC.md", encoding="utf-8").read()
lines = text.split("\n## 7. ")[0].split("\n")
row = re.compile(r"\| *\**([A-ZÁÉÍÓÖŐÚÜŰ]+-\d+[a-z]?)\b")

if args[0] == "next" and len(args) == 2:
    numbers = re.findall(rf"(?<![\w-]){re.escape(args[1])}-(\d+)", text)
    print(f"{args[1]}-{max(map(int, numbers), default=0) + 1}")
elif all(re.fullmatch(r"[A-ZÁÉÍÓÖŐÚÜŰ]+-\d+[a-z]?", a) for a in args):
    for number, line in enumerate(lines, 1):
        match = row.match(line)
        if match and match[1] in args:
            print(f"{number}: {line}")
else:
    limit = int(args[1]) if len(args) > 1 else 25
    hits = [(n, l) for n, l in enumerate(lines, 1) if re.search(args[0], l, re.I)]
    if not hits:
        print("no match")
    for number, line in hits[:limit]:
        print(f"{number}: {line[:160]}")
    if len(hits) > limit:
        print(f"+{len(hits) - limit} more: narrow the search")
PY
