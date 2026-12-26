# Contributing

Contributors fork and open a pull request. `main` takes no direct pushes or force-pushes, and a PR merges after the `linux` and `windows` checks pass. Do not open empty or placeholder PRs.

The owner may push small fixes straight to `main`. A new adapter, a new feature, or a large change lands through a pull request.

## Rules

- One PR, one real change. Each adapter is its own PR. Drive-by noise is not.
- `palette.json` is the color and version source. Adapters map it. Do not invent a second palette.
- The installer is OS/app based (`linux/arch`, `macos`, `windows`). Never key off a machine name.
- If an app is not installed and none of its alternate paths exist, skip it and continue.
- `install.sh` / `install.ps1` are interactive by default. No Node, no build. Agents use `--all` / `-All`. Do not add a Python installer.
- Each adapter is that app's native theme, plugin, or extension. Sideload it locally. Do not list it on a marketplace yet.

## Checks

```bash
npm run build
npm test
pwsh tests/test_install.ps1
```

`npm test` runs the type, build, version, color, and bash installer checks. `npm run colors:check` fails when an adapter has a color that is not in `palette.json`. A shade the palette does not name goes in `ADAPTERS` in `colors.ts`, or in `ROLES` when it has one text role, and a new adapter goes in `ADAPTERS`. `npm run colors:contrast` lists text under 4.5:1.

A new adapter also needs its app folder and a config of the user's own in both `tests/test_adapters` files. The bash tests take that folder from `app_dir` in `tests/lib.sh`. `bash tests/test_install.sh terminals` runs one part.

`stillwater.css` must match `palette.json` after `npm run build`.

## Versions

`palette.json` holds the version, and `npm run bump -- <patch|minor|major>` writes it into every adapter file that stamps one. A new adapter or a palette change is a minor bump. A fix is a patch. Merging a bump to `main` tags and releases it.

## Showcase image

`npm run showcase` redraws `showcase/showcase.png`, the README image, from `palette.json`. The app windows are HTML in `showcase/apps.ts`, rendered by Playwright's Chromium, which the command installs. Text is skeleton bars, so keep names, paths, and messages out of it. Run it after a palette change and commit the PNG.
