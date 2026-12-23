---
name: release
description: Wingmate's release order (version bump, CHANGELOG, SPEC, preflight, push, tag, CI and release, install on the Mac). Use when the owner approves a deploy or release, or asks how releasing works.
---

# Releasing Wingmate

Deploy only when the owner has approved it. Never push untested code to `main` (failed CI
e-mails the owner); never install a build whose tests have not all passed.

## Two kinds of release (spec U-6…U-10)

The owner tries changes in the local Dev build first (`./scripts/dev.sh`, spec U-13), so the default is public (U-14).

- **Publish to everyone** – the default for "deploy" and for a plain "mehet". Bump the **middle**
  number, last becomes 0 (1.7.4 → 1.8.0; also straight from a public 1.7.0). Merge the `WhatsNew`
  entries of the cycle's test builds (if any) into one `1.8.0` entry (drop the test entries), and the
  CHANGELOG sections of the cycle into `[1.8.0]`. Add one row to the SPEC version table for 1.8.0.
- **Test build** – only when the owner explicitly asks for one ("teszt build", "mehet tesztre"): only
  the owner gets it. Bump the **last** number (1.7.2 → 1.7.3). The tag makes `release.yml` publish a
  GitHub *prerelease*; only apps with *Settings › About › Beta updates* on install it. Give it its own
  `WhatsNew` entry. There is no test list in the app (spec TL-5): what to test goes only in the
  message to the owner (step 4).

The steps below are the same for both.

Before step 1 run `./scripts/deploy-status.sh start X.Y.Z public` (`test` for a test build)
and `./scripts/deploy-status.sh step 1 "Checks"`; before step 2 `… step 2 "Version bump"` (spec
CS-16). `release.sh` reports the rest. If you stop earlier: `./scripts/deploy-status.sh fail "<error>"`.

1. `./scripts/check.sh` passes (`CHECK lint=pass tests=pass`).
2. Bump `MARKETING_VERSION` in `project.yml`. In `CHANGELOG.md` turn `[Unreleased]` into
   `[X.Y.Z] - YYYY-MM-DD` (keep an empty `[Unreleased]` above it). In `docs/SPEC.md` update the
   status line (`> Állapot: **vX.Y elfogadva** · Utolsó módosítás: …`), add a row to the version
   table (section 7, newest on top) and the requirement rows. Do all of it in one step. Commit.
3. `./scripts/release.sh X.Y.Z` **in the background** (15–30 min, longer when GitHub has no free runner), then end the turn: you are woken
   when it finishes. Do not poll it. It runs preflight, pushes `main` and the tag, waits for CI and
   the release build, restarts the app so it updates itself, checks that it keeps running, and
   prints `RELEASE ok` or `RELEASE FAILED: <reason>`. With `--no-install` it stops once published (the owner installs later). The UI tests are not part of it: run them
   (`./scripts/uitest.sh github` after the release commit, before `release.sh`) only when the owner
   explicitly asks for them (spec U-28); a failing one then stops the release. After a failure: fix, commit and run it again.
   If the tag is already pushed, do not change the code for a runner problem: run it again as it is.

When something goes wrong:
- A cloud session (claude.ai/code) cannot release: its git proxy refuses tag pushes and ref writes
  through the API. It stops after pushing `main` and tells the owner to run on the Mac, in the
  Wingmate folder: `git fetch origin && git tag vX.Y.Z origin/main && git push origin vX.Y.Z`,
  then restart Wingmate once the release is out (or continue in a session running on the Mac).
- A launch crash after adding a privacy-sensitive API means a missing `NS…UsageDescription` in
  `project.yml`. A build that crashes at launch cannot update itself: install the fix with
  `./scripts/install.sh vX.Y.Z`.
- Going back (spec RF-21): `./scripts/install.sh v<previous>`; for an older tag it also turns
  automatic updates off (`updatesManual`), or the app would update itself again. Turn them back on in
  Settings › About once a fixed version is out.

4. Tell the owner it is installed (for a test build: "only you have it"; when published: "everyone
   gets it within 6 hours"), with a list of what to test in this version, grouped by feature,
   with the log to send if something fails. Several agents work here, so the list covers the **whole
   version**: every commit since the previous public tag (`git log v<previous>..HEAD`, the CHANGELOG
   section), not only your own work.

Homebrew cask: `Packaging/Homebrew/Casks/wingmate.rb`, copied to the tap repo
`Kera77/homebrew-wingmate` (Homebrew 7 needs `brew trust kera77/wingmate`).
At the first public release after the rename (1.10.0), once its GitHub release is out, run
`./scripts/tap-rename.sh` (spec RN-12): it creates the new tap, points the old one there and
removes the old cask. Never rename the old tap repo: Homebrew refuses the redirect.
