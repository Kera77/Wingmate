#!/usr/bin/env python3
"""Several Claude agents in one repository (spec U-29…U-33), run by Claude Code's hooks.

  start   SessionStart: tells the new session which other agents work in this repository, on which files
  pre     PreToolUse: blocks git commands that would touch other agents' work (U-30), a second release
          (U-31) and editing a file another agent has uncommitted changes in (U-32)
  post    PostToolUse: notes the edited file in this session's record (U-32)
  end     SessionEnd: removes this session's record and locks
  list    prints the agents and their files
  unlock release    frees the release lock
  selftest

The records live in ~/.claude/wingmate-agents/<session>.json, where Wingmate reads them (U-33).
Exit 2 blocks a tool call (its stderr goes to Claude); every other failure lets the call through.
"""
import json
import os
import re
import shlex
import subprocess
import sys
import time

HOME = os.path.join(os.path.expanduser("~"), ".claude", "wingmate-agents")
LOCKS = os.path.join(HOME, "locks")
FRESH = 12 * 3600          # an agent quiet longer than this is gone
RELEASE_FRESH = 3 * 3600   # a release lock older than this is stale
# Files every agent may touch with small edits (CLAUDE.md "Several agents at once").
SHARED = re.compile(r"(^|/)(CHANGELOG\.md|CLAUDE\.md|docs/SPEC\.md|docs/HELP\.md|docs/BACKLOG\.md|WhatsNew[^/]*\.swift)$")
EDIT_TOOLS = {"Edit", "MultiEdit", "Write", "NotebookEdit"}


def git(cwd, *args):
    try:
        return subprocess.run(["git", "-C", cwd, *args], capture_output=True, text=True, timeout=5).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def repo_of(cwd):
    """(checkout root, shared .git directory) or (None, None) outside a repository."""
    root = git(cwd, "rev-parse", "--show-toplevel")
    if not root:
        return None, None
    common = git(cwd, "rev-parse", "--git-common-dir")
    return root, os.path.realpath(os.path.join(cwd, common))


def record_path(session):
    return os.path.join(HOME, re.sub(r"[^A-Za-z0-9_-]", "_", session) + ".json")


def load(path):
    try:
        with open(path) as handle:
            return json.load(handle)
    except (OSError, ValueError):
        return None


def save(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    temp = path + ".tmp"
    with open(temp, "w") as handle:
        json.dump(data, handle)
    os.replace(temp, path)


def others(session, common, now):
    """The other live agents' records in the same repository."""
    found = []
    for name in os.listdir(HOME) if os.path.isdir(HOME) else []:
        data = load(os.path.join(HOME, name)) if name.endswith(".json") else None
        if not data or data.get("session") == session or data.get("common") != common:
            continue
        if now - data.get("updated", 0) <= FRESH:
            found.append(data)
    return found


def dirty(root, path):
    """The file has uncommitted changes in that checkout."""
    return bool(git(root, "status", "--porcelain", "--", path))


def describe(data):
    where = data.get("root", "?")
    branch = git(where, "branch", "--show-current") or "detached"
    return f"session {data.get('session', '?')[:8]} in {where} (branch {branch})"


# MARK: - Git commands that touch others' work (U-30)

def risky_git(command, main_checkout):
    """Why the command is refused, or None."""
    for segment in re.split(r"&&|\|\||[;|\n]", command):
        try:
            words = shlex.split(segment)
        except ValueError:
            words = segment.split()
        if "git" not in words:
            continue
        rest = words[words.index("git") + 1:]
        while rest and rest[0] in ("-C", "-c"):
            rest = rest[2:]
        if not rest:
            continue
        sub, args = rest[0], rest[1:]
        short = "".join(a[1:] for a in args if a.startswith("-") and not a.startswith("--"))
        if sub == "add" and ({"-A", "--all", ".", "./", "-u", "--update", ":/", "*"} & set(args) or "A" in short):
            return "`git add -A/./-u` would take other agents' changes too: add your own files by name."
        if sub == "commit" and ("--all" in args or "a" in short):
            return "`git commit -a` would commit other agents' changes too: add your own files by name, then commit."
        if sub == "stash" and not (args and args[0] in ("list", "show")):
            return "`git stash` would take away other agents' uncommitted work."
        if sub == "reset" and {"--hard", "--merge", "--keep"} & set(args):
            return "`git reset --hard` would throw away other agents' uncommitted work."
        if sub == "clean":
            return "`git clean` would delete other agents' new files."
        if sub == "restore" and not ("--staged" in args and not {"--worktree", "-W"} & set(args)):
            return "`git restore` would throw away uncommitted changes, maybe another agent's."
        if sub == "checkout" and ("--" in args or "." in args or "f" in short or "--force" in args):
            return "`git checkout -- <files>` would throw away uncommitted changes, maybe another agent's."
        if sub in ("checkout", "switch") and main_checkout:
            return "Switching branches in the main checkout moves every agent working here: use a worktree (EnterWorktree)."
        if sub == "push" and ("--force" in args or "f" in short or "--force-with-lease" in args):
            return "No force push."
    return None


# MARK: - Hooks

def start(event):
    root, common = repo_of(event.get("cwd", "."))
    if not root:
        return 0
    session = event.get("session_id", "")
    now = time.time()
    record = load(record_path(session)) or {"session": session, "files": {}}
    record.update(cwd=event.get("cwd"), root=root, common=common, updated=now)
    save(record_path(session), record)
    lines = []
    for data in others(session, common, now):
        files = [os.path.relpath(p, data["root"]) for p in data.get("files", {}) if dirty(data["root"], p)]
        lines.append(f"- {describe(data)}: " + (", ".join(sorted(files)) if files else "no uncommitted files yet"))
    if lines:
        print("Other Claude agents are working in this repository right now (CLAUDE.md \"Several agents at once\"):")
        print("\n".join(lines))
        print("Leave their files alone; if you will edit code, consider your own worktree (EnterWorktree).")
    return 0


def pre(event):
    tool = event.get("tool_name", "")
    data = event.get("tool_input", {}) or {}
    cwd = event.get("cwd", ".")
    session = event.get("session_id", "")
    root, common = repo_of(cwd)
    if not root:
        return 0
    now = time.time()
    if tool == "Bash":
        command = data.get("command", "")
        main_checkout = os.path.realpath(os.path.join(root, ".git")) == common
        reason = risky_git(command, main_checkout)
        if reason:
            print(f"Blocked (several agents work here): {reason} If the owner really wants it, ask them to run it.",
                  file=sys.stderr)
            return 2
        if runs_release(command):
            return release_lock(session, cwd, now)
        return 0
    if tool not in EDIT_TOOLS:
        return 0
    path = os.path.realpath(data.get("file_path") or data.get("notebook_path") or "")
    if not path or SHARED.search(path):
        return 0
    for other in others(session, common, now):
        if path in other.get("files", {}) and dirty(other["root"], path):
            print(f"Blocked: another agent ({describe(other)}) has uncommitted changes in "
                  f"{os.path.relpath(path, root)}. Do not edit it; tell the owner, or wait until it is committed.",
                  file=sys.stderr)
            return 2
    return 0


def runs_release(command):
    """The command starts release.sh; merely naming it (grep, a commit message, an edit) does not."""
    for segment in re.split(r"&&|\|\||[;|\n]", command):
        try:
            words = shlex.split(segment)
        except ValueError:
            words = segment.split()
        while words and (words[0] in ("bash", "sh", "zsh", "time", "nohup", "exec", "env") or "=" in words[0]):
            words = words[1:]
        if words and os.path.basename(words[0]) == "release.sh":
            return True
    return False


def release_running():
    """A release.sh runs now: the lock means nothing once it has ended, even if its session stays open."""
    return subprocess.run(["pgrep", "-f", r"release\.sh [0-9]"], capture_output=True).returncode == 0


def release_lock(session, cwd, now):
    path = os.path.join(LOCKS, "release.json")
    held = load(path)
    if (held and held.get("session") != session and now - held.get("at", 0) <= RELEASE_FRESH
            and release_running()):
        minutes = int((now - held["at"]) / 60)
        print(f"Blocked: another agent started a release {minutes} min ago ({held.get('cwd')}). Only one release at a "
              "time: tell the owner. A stale lock goes with `python3 scripts/agents.py unlock release`.", file=sys.stderr)
        return 2
    save(path, {"session": session, "cwd": cwd, "at": now})
    return 0


def post(event):
    data = event.get("tool_input", {}) or {}
    path = data.get("file_path") or data.get("notebook_path")
    if event.get("tool_name") not in EDIT_TOOLS or not path:
        return 0
    root, common = repo_of(event.get("cwd", "."))
    if not root:
        return 0
    session = event.get("session_id", "")
    now = time.time()
    record = load(record_path(session)) or {"session": session, "files": {}}
    record.update(cwd=event.get("cwd"), root=root, common=common, updated=now)
    record.setdefault("files", {})[os.path.realpath(path)] = now
    save(record_path(session), record)
    return 0


def end(event):
    session = event.get("session_id", "")
    for path in [record_path(session), os.path.join(LOCKS, "release.json")]:
        data = load(path)
        if data and data.get("session") == session:
            os.remove(path)
    return 0


def list_agents():
    now = time.time()
    for name in sorted(os.listdir(HOME)) if os.path.isdir(HOME) else []:
        data = load(os.path.join(HOME, name)) if name.endswith(".json") else None
        if data and now - data.get("updated", 0) <= FRESH:
            files = [os.path.relpath(p, data["root"]) for p in data.get("files", {}) if dirty(data["root"], p)]
            print(f"{describe(data)}: {', '.join(sorted(files)) or '-'}")
    lock = load(os.path.join(LOCKS, "release.json"))
    if lock and release_running():
        print(f"release lock: session {lock.get('session', '?')[:8]}, {int((now - lock.get('at', 0)) / 60)} min ago")
    return 0


def selftest():
    assert risky_git("git add -A", False)
    assert risky_git("cd x && git add .", False)
    assert risky_git("git -C /tmp commit -am 'x'", False)
    assert risky_git("git stash", False) and not risky_git("git stash list", False)
    assert risky_git("git reset --hard HEAD", False) and not risky_git("git reset HEAD file", False)
    assert risky_git("git checkout -- a.swift", False)
    assert risky_git("git switch main", True) and not risky_git("git switch main", False)
    assert risky_git("git restore a.swift", False) and not risky_git("git restore --staged a.swift", False)
    assert risky_git("git push --force", False) and not risky_git("git push origin main", False)
    assert not risky_git("git add scripts/agents.py CLAUDE.md && git commit -m 'add a file'", False)
    assert not risky_git("git status --short; git diff --stat", False)
    assert SHARED.search("/x/docs/SPEC.md") and not SHARED.search("/x/Wingmate/Sources/Notch/NotchView.swift")
    assert runs_release("./scripts/release.sh 1.72.0") and runs_release("cd x && bash scripts/release.sh 1.7.1")
    assert runs_release("DEVELOPER_DIR=/x ./scripts/release.sh 1.7.1 2>&1 | tail -3")
    assert not runs_release("grep -n x scripts/release.sh") and not runs_release("sed -n 1,9p scripts/release.sh")
    assert not runs_release("git commit -m 'release.sh: restart a run'")
    print("AGENTS selftest ok")
    return 0


def main():
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "selftest":
        return selftest()
    if command == "list":
        return list_agents()
    if command == "unlock" and sys.argv[2:] == ["release"]:
        path = os.path.join(LOCKS, "release.json")
        if os.path.exists(path):
            os.remove(path)
        print("release lock freed")
        return 0
    hooks = {"start": start, "pre": pre, "post": post, "end": end}
    if command not in hooks:
        print(__doc__)
        return 0
    try:
        return hooks[command](json.load(sys.stdin))
    except Exception as error:  # a broken hook must never stop the agent's work
        print(f"agents.py {command}: {error}", file=sys.stderr)
        return 0


if __name__ == "__main__":
    sys.exit(main())
