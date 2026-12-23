# Wingmate – notes for Claude

Personal macOS notch app (SwiftUI + AppKit agent app, no sandbox, Swift 6 strict concurrency,
XcodeGen `project.yml`). The owner writes in Hungarian: **answer in Hungarian**. The app's UI
text is English. Requirements live in `docs/SPEC.md` (Hungarian, numbered rows such as `B-8`,
`N-10`; check that a number is free before using it), changes in `CHANGELOG.md` (`[Unreleased]`).
When a request mixes fixes or changes with something new that needs specifying, write the SPEC rows
first, then do all the fixes and the new work together in one go.
Unplanned ideas live in `docs/BACKLOG.md`: read or add to it only when the owner asks about the
backlog or asks to put something there.

## Checking a change

Run `./scripts/check.sh` after every change (swiftlint --strict + xcodebuild test, ~30 s; prints
`CHECK lint=… tests=…`). On lint or compile errors use the `swiftlint-rules` skill.
A new privacy-sensitive API (Bluetooth, Speech, camera…) needs its `NS…UsageDescription` in
`project.yml`, or macOS kills the app at launch; tests do not catch launch crashes.

UI tests (spec U-25…U-28): a new module or visible feature comes with its UI test in `WingmateUITests/`
(U-26). They are slow: run them only when the owner explicitly asks, here (`./scripts/uitest.sh`, takes
over the pointer for a few minutes; prints `UITEST passed=… failed=…`) or on GitHub
(`./scripts/uitest.sh github`). Never on your own, not even before a release (U-28).

## Trying a change locally (spec U-13, U-15)

**Always the Dev app first:** every change goes only into the Dev app; then send the owner the list of
what to test in it. Nothing goes further (no release) without the owner's word: public release only
when the owner says so, a beta (test build) only when the owner explicitly asks for one.

After `check.sh` passes, run `./scripts/dev.sh` (prints `DEV running …` or `DEV FAILED: …`): it builds the
Debug app and runs it as "Wingmate Dev" in a window that imitates a notched display, while the installed
Wingmate stays in the notch (own permissions and settings, no self-update). **This is always the setup:**
the stable Wingmate in the notch, the Dev build in its own window (its Dock icon brings that window
forward). Never use `./scripts/dev.sh notch` (it replaces the installed one in the notch) unless the
owner asks for it; global shortcuts, trackpad gestures and other system-wide parts are off in the
window, so say which items of the test list can only be tried after a release. The owner tries the change there; tell them in
one or two lines what to try. `./scripts/dev.sh copy` first copies the installed app's settings to the Dev build. `./scripts/dev.sh stop` quits the Dev build. Commit each package the owner
accepts; several packages may collect before a release.

## Releasing

Only when the owner approves a release; then follow the `release` skill step by step.
Default (spec U-14): "mehet" (or any plain release approval) means the **public** `1.(x+1).0` release.
A **test build** (`1.x.y`, y+1, GitHub prerelease, only the owner's app gets it, U-6) goes out only when
the owner explicitly asks for one ("teszt build", "mehet tesztre"). Once the
new version is installed and running on the Mac, always send the owner a list of what to test
in it (grouped by feature, with the log to send if something fails), covering the **whole version**
(every commit since the previous release, by any agent), not only your own changes.

## Where things are

- `Wingmate/Sources/Notch/` – the notch panel (one `NotchController` per display, `NotchManager`).
- `Wingmate/Sources/Features/<Module>/` – modules. `App/AppServices.swift` lists the services,
  `App/Theme.swift` the shared colours, motion and controls.
- Logs: `~/Library/Logs/Wingmate/*.log`, the Dev build's in `~/Library/Logs/Wingmate Dev/` (no message content is logged).

## New modules

Every module is resizable from its bottom right corner (spec RS-1…RS-6): a new `FeatureID` is
resizable automatically, so its view must fill the size it gets (`maxWidth/maxHeight: .infinity`,
lists and grids that grow, no fixed panel-wide frames). Side lists scale with
`Responsive.share(_:of:in:)` and `.readWidth(_:)` (`App/Responsive.swift`). Check it small and large.
Keep text sharp on 1× displays (spec D-40): computed offsets, positions and sizes go on whole points
(`sharpOffset`, `sharpPosition`, `.whole`, `wholePoints()` for rows of text in a scrolled list).

## Onboarding stays current

The first-launch tour and the per-module first-use tips (SPEC OB-14…OB-29) must match the app.
Whenever a module or feature is added, or a gesture, button or setting location changes, update
the affected tour step and the module's tip in the same change, without being asked (a new
`FeatureID` needs a new tip and a 2–3 sentence description in `OnboardingModuleTexts`; tests check
this). Mention it in the CHANGELOG entry.
The user guide `docs/HELP.md` (what Wingmate Help answers from, spec AI-23) must match the app too:
update it in the same change, in user terms only (no code, paths, frameworks or row numbers; a test checks).
Every new, changed or removed feature counts: its module's section, and each setting by its visible name in
*Settings, page by page* (SPEC AI-51; a test fails on a setting the guide does not name). Delete what no longer holds.
Every user-visible new feature or change also gets a short line (icon, title, one sentence) in
`WhatsNew.releases` under the version being released (SPEC WN-4): after an update the app shows
these once as "What's new". A test fails if the running version has no entry.

## Privacy

- Never read the Claude Code credentials (keychain) from the shell; only the app reads them.
- The owner's e-mail address and other personal data must not go into requests to outside services.
- The repository is public: no keys, tokens or screenshots in it.

## Several agents at once (spec U-29…U-33)

Several Claude sessions may work in this repository at the same time (e.g. one releasing, one on
the Dev app, one on a fix). The repository's hooks (`scripts/agents.py`, `.claude/settings.json`)
enforce the hard rules: they block git commands that would take or drop others' work, a second
release, and editing a file another session has uncommitted changes in. Do not work around a block:
tell the owner. On top of that:

- At the start the hook lists the other agents and their files (`python3 scripts/agents.py list`
  shows it again). Changes you did not make belong to another agent: never revert, reformat or commit them.
- Writing code while another agent works in the main checkout: work in your own worktree
  (EnterWorktree). Releases happen only from the main checkout; once the owner approves your
  work, commit on your branch, then bring it to `main` with `git merge --ff-only` (or ask the owner).
- One Dev app for everyone: `dev.sh` says `DEV BUSY` when another checkout's Dev app runs; then
  tell the owner instead of stopping it. A running release owns `CHANGELOG.md`, the version and the tags.
- Shared files (`docs/SPEC.md`, `CHANGELOG.md`, `docs/HELP.md`, `CLAUDE.md`, `WhatsNew`): small,
  local edits only; take a SPEC number with `./scripts/spec.sh next X` just before writing the row.
- A failing `check.sh` may be another agent's half-done work: check whether the error is in your files.
- Commit only when your work is done and the owner approved it, and only your own files:
  `git add <your files>`, `git commit`; if a shared file also holds another agent's lines, stage
  just your hunks (write them to a patch and `git apply --cached` it; `git add -p` is interactive).
  No push unless it is part of an approved release.

## Keeping sessions small

Read only the part of a file you need (`grep -n`, then `sed -n a,bp`); filter long command
output (`check.sh` and `preflight.sh` already print one result line). Commit after each
approved package so the git status at session start stays short.

- One approved package = one session: after the release and the test list, tell the owner a new
  session is worth starting.
- Do not re-read a file you just edited; make several small edits in one step and run
  `check.sh` once per coherent set of changes, not after every tiny edit.
- `docs/SPEC.md` is huge: look things up with `./scripts/spec.sh` (`N-36` full row, `next N` next free
  number, `<regex>` shortened matches), not with `grep` or `sed`.
- Pick the model by the task's complexity: Sonnet when it is enough (small, clear fixes, text and docs,
  a change in one known place), Opus when the work needs the strength (a new feature over several files,
  tricky gestures, animation or concurrency, a bug whose cause is unknown). At the start of a task say in
  one line which one fits and ask the owner before switching; do not switch on your own.
- Keep replies short: the result, the risks, the open questions.
- Do not start subagents on your own. When one would clearly help (e.g. two independent
  features in parallel), say so: propose it with the reason, the extra cost and the model each one
  would run on (pick it by its part's complexity, as above: Sonnet or Haiku for searching and simple
  parts, Opus for hard ones); start it only after the owner approves.
