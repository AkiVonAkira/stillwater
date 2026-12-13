# T3 Code adapter

`t3/stillwater.json` is generated. Do not edit it by hand.

## Sources

- `palette.json` owns the colors. `npm run build` writes them into the theme as `--stillwater-*` CSS variables and as the dark color roles.
- `t3/roles.ts` maps each T3 color role to a palette key. Tints that are not in the palette and the light variant stay explicit there.
- `t3/observatory.css` owns the header and scrollbar gradient, glass cards, nested composer radii, question-card framing, and selected sidebar row shadow. Its tokens follow `packages/ui/src/tokens.css` in the Observatory checkout.
- Fonts, font sizes, chat width, and sidebar layout are T3 client settings, not theme. The theme never sets them. It does widen the thread details card through `--thread-details-panel-width`, which ChatCanvas measures, and centers the chat lane on the window from spare lane padding, so the lane never narrows.

## Edit, build, apply

1. Call the `t3_theme_read` MCP tool for the current color roles, CSS limits, and stable selectors. Use only those selectors, or a `data-*` attribute you confirmed with `npm run t3:capture -- --probe <file.js>`.
2. Edit `t3/observatory.css` or `t3/roles.ts`.
3. `npm run build` writes the theme and fails when the CSS breaks a T3 rule: more than 100,000 characters (T3's `THEME_CSS_MAX_LENGTH`), `@import`, `image-set()`, or a `url()` that is not `data:` or `#id`. `npm run build:check` fails when a committed generated file is stale.
4. `npm run t3:capture` screenshots the installed T3 client, before and after. See below.
5. `npm run t3:apply` builds and runs the real installer (`install.ps1 t3` or `install.sh t3`), which publishes and selects the `stillwater` theme. The plain installer needs no Node. It copies the committed JSON.

Rollback: select a built-in theme in T3's appearance settings, or check out an earlier commit and run `npm run t3:apply`.

When a client shows Stillwater's colors but none of the glass, gradient, or corners, it has a saved custom theme with the id `stillwater`, such as an old import. A custom theme overrides the published one with the same id, and an imported copy has no CSS. Remove that custom Stillwater with the trash icon in Settings → Appearance, then select Stillwater again. The capture cannot catch this, because it runs with a clean client.

## Capture

`npm run t3:capture` loads the frontend assets from the local T3 server at `http://127.0.0.1:3773` into headless Chromium. Every API call and the RPC WebSocket are answered from `t3/capture-fixture.ts`, so the real app renders synthetic projects, threads, and messages with explicit fixture preferences. The browser never opens a WebSocket to the server, sends no credentials, and reads no private T3 data. The only non-asset server request is the public `/.well-known/t3/environment`, for the protocol version and capabilities.

- `--before <theme.json>` defaults to the published `stillwater` theme, the one live now. `--after` defaults to `t3/stillwater.json`.
- Output goes to `<tmp>/stillwater-t3-capture/`, one timestamp per run. It captures the thread, scrollbar gutter at middle and end, selected row, drag-over, thread-mention tooltip, composer focus, question card, model menu, and Settings dialog at 2000 by 1258 and 1440 by 900. It also captures the thread and sidebar at 390 by 844 and records the wide desktop. The JSON report file has the measured shadows, gutter pixels, RPCs, and blocked requests. Missing required controls or mismatched shadows, active fill, focus feedback, question framing, or gutter continuity fail the command.
- `--probe <file.js> --layout <file.json>` writes the JSON's keys to localStorage and reloads before the probe runs. Use it to open a right panel surface: `t3code:right-panel-state:v2` with `byThreadKey["fixture-env:thread-row"]` set to `{ isOpen, surfaces, activeSurfaceId }` and the store `version` from `apps/web/src/rightPanelStore.ts`.
- In PowerShell, use `npm.cmd run t3:capture -- --out <dir>` when passing flags. The npm PowerShell shim drops the named flags in this environment.
- `npm run t3:bench` measures what the theme costs while scrolling. It loads a 400-message thread at 1440 by 900, swaps the theme's adopted stylesheet in place the way a theme switch does, and scrolls 5,400 px with the cursor on the timeline, 5 runs per stage. It reads Chromium's style recalc time for each scroll. It fails when the theme is over 1.2x the no-CSS base, or when the base stays over 1.2x after the theme is removed in the same session (the T3 Clawd failure). It then times Settings switching from General to Appearance, click to paint, in a fresh page per stage, and fails over 1.7x the base. A `:has()` whose argument searches a subtree, such as `:root:has([attr])`, slows every element insert under it without showing up in scroll or style recalc time. Run it after adding a `:has()` or `[class*=]` selector. `--after <theme.json>` benches another theme.
- A new T3 nightly can change the protocol. When the thread does not render, the tool saves the page and names the file. Check the RPC list in the report against `packages/contracts` in the T3 source.
