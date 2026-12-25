# Stillwater

A personal color theme. `palette.json` holds the colors, each app folder is an adapter, and `install.sh` / `install.ps1` install them by OS and app. [CONTRIBUTING.md](CONTRIBUTING.md) has the rules and checks. This file covers how the owner asks for work and what has gone wrong before.

## How work is asked for

- Requests are short: an app, a symptom, sometimes a guess ("discord is so slow, update the theme classes maybe?"). Treat the guess as a lead. Find the cause before you change anything. Toggling animations did not fix that lag.
- Small fixes, such as a color, a font, a selector, or a doc line, commit and push straight to `main`. A new adapter, a new feature, or a large change goes through a PR: branch, push, open the PR, wait for CI, then merge.
- The `main` ruleset requires a PR, the `linux` and `windows` checks, and no force-push or deletion. Repo admins bypass it, so the owner's account, and an agent using it, can push small fixes straight to `main`. GitHub prints "Bypassed rule violations" on that push; it is expected. Never force-push `main`.
- Two adapters means two PRs.
- In a stack, retarget the next PR to `main` before you merge the bottom one with `--delete-branch`. Deleting its base branch closes the next PR instead of retargeting it.
- "Install it" means run the real installer on this machine, such as `pwsh ./install.ps1 t3` or `bash install.sh t3`. Do not hand-edit the app's live config in place of the adapter.
- When the owner gives a value ("it should be 8px"), use that value, not the nearest one you found elsewhere.

## Done means

1. `npm run build`, `npm test`, and `pwsh tests/test_install.ps1` pass, and the PR's CI is green. CI runs the bash tests on Ubuntu with `LANG=C.UTF-8`. Git Bash on Windows differs (fork limits, path assertions, no `python3`, byte-counted keymap widths), so a Git Bash pass is not done. Docker `node:22` with `-e LANG=C.UTF-8` matches CI.
2. You looked at the themed app yourself. Take the screenshot and check the change and the elements around it. A fix that breaks its neighbor is the common failure: re-adding a Spotify panel broke the full-height album art. The owner should not be the one sending the screenshot.
3. No text is clipped.
4. An adapter that can carry a version takes it from `palette.json`, shows it in `--list`, and has a line in `STAMPS` in `version.ts`.

## Tests

- The installer tests run the real `install.sh` and `install.ps1` against an empty home. Add a case there for a new adapter or an installer bug, written to fail on `main` first.
- Adapters change a config the user already has only through `stillwater_write_back`, `stillwater_write_json`, `stillwater_append_line` or `stillwater_replace_config` in `install/lib.sh`, and `Set-StillwaterConfig` or `Copy-StillwaterConfig` in `install/lib.ps1`. They keep the first original as `FILE.bak`. The adapter test fails on a direct write.
- Do not add tests that restate picker labels, next-step text, or a hard-coded version. Read the version from `palette.json`.
- Run an install that is not `--dry-run` only with `STILLWATER_HOME` set to a temp folder. Adapters such as Spicetify call the app's own CLI.

## Installer speed

Adapter `status` runs every time the picker opens. Keep it to file checks: no fork per line in bash and no `Get-Command` in a loop in pwsh. A removed adapter's status once took 14 s on Git Bash from a `sed` per CSS line.

## Contrast

When one token reads badly, check every ink and surface pair in that adapter, not only the one reported. Dark ink on the dark canvas came back twice in the T3 adapter: first the warning pencil, then the NEW badge and muted labels.

## Speed

Theme CSS for Electron apps (Vencord, Equicord, Spicetify) has to stay cheap. Broad selectors like `[class*=...]` combined with `:has()` made Discord lag. Target specific classes. The installer test fails on a `[class^=]` or `[class*=]` subject under `:has()` in a theme file, but it cannot see what an `@import` loads. Improved Spotify Controls is vendored into Midnight for that reason: its nameplate rule cost about 25 ms of style recalc per DOM change in a Discord-shaped fixture, and 2 ms rewritten. To fix a slow imported snippet, vendor it and rewrite the rule.

"Update classes" means run `npm run update-classes`. It renames stale Discord class names in every `vencord/*/Stillwater.theme.css` with the map behind https://syndishanx.github.io/Website/Update_Classes.html. `npm run update-classes -- --check` lists them without writing. Class names alone do not cause lag; check the selectors too.

## Writing

- README, picker text, and installer output stay short and plain. No "then reload" filler and no help boxes nobody asked for.
- Commit subjects are one sentence naming the visible effect, like "Lighten T3 warning ink so status icons stay visible on the dark canvas." Use the owner's wording when they give one.

## Shell profile

The fetch banner shows once per interactive terminal tab, Windows Terminal or Voltius alike. It never shows in agent shells or in `-File` or `-Command` launches, unless the launch also passes `-NoExit`, as Rex does for every tab. Starship icons stay in the BMP, because ConPTY counts supplementary-plane icons as two cells and shifts the pill's right cap.
