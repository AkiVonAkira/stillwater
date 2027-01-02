// Checks every adapter against palette.json, and measures the contrast of its text.
//   npm run colors:check      fails when an adapter drifts from the palette
//   npm run colors:contrast   lists the text pairs under WCAG AA, 4.5:1
import { readdirSync, readFileSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = dirname(fileURLToPath(import.meta.url));

type Palette = { [key: string]: string | { [key: string]: string } };

const { palette, hexMap } = JSON.parse(readFileSync(join(ROOT, "palette.json"), "utf8")) as { palette: Palette; hexMap: { [from: string]: string } };
const named = new Map<string, string>();
for (const [key, value] of Object.entries(palette)) {
  if (typeof value !== "string") for (const [name, hex] of Object.entries(value)) named.set(`syntax.${name}`, hex.toLowerCase());
  else if (value.startsWith("#")) named.set(key, value.toLowerCase());
}
const inPalette = new Set(named.values());

// Text roles that palette.json has no color for. A pair names one as it names a palette color, and only an adapter with that pair may use the shade.
const ROLES: { [role: string]: string } = {
  suggestion: "#7a7662", // quieter than syntax.comment, which it can sit beside
  deletedFile: "#bf7168", // calmer than error
};
const expected = (name: string) => named.get(name) ?? ROLES[name];

// Shades an adapter needs that palette.json does not name. Anything else is drift.
const LIFT = ["#2a3a3c"]; // hover and active rows
const DISCORD = ["#000000", "#40a258", "#d83a41", "#cc954c", "#9147ff", "#82838b"]; // shadows, and Discord's own status colors that the theme matches or names in a comment
const DISCORD_ICONS = ["#45a366", "#ffc04e", "#da3e44", "#c12a35", "#84858d"]; // status icon fills the selectors match

// Each text role, as [ink key, surface key, palette name of the ink, palette name of the surface].
type Pair = [ink: string, surface: string, inkName?: string, surfaceName?: string];
type Adapter = { files: string[]; extra?: string[]; pairs: Pair[] };

const terminal = (bg: string, fg: string, selection: string, red: string, brightBlack: string, link?: string): Pair[] => [
  [fg, bg, "text", "canvas"],
  [fg, selection, "text", "selection"],
  [red, bg, "error", "canvas"],
  [brightBlack, bg, "syntax.comment", "canvas"],
  ...(link ? [[link, bg, "accent", "canvas"] as Pair] : []),
];
const discord: Pair[] = [
  ["--text-3", "--bg-4", "text", "canvas"],
  ["--text-4", "--bg-4", "textMuted", "canvas"],
  ["--text-4", "--bg-2", "textMuted", "canvasRaised"],
  ["--text-5", "--bg-4", "textFaint", "canvas"],
  ["--text-3", "=selection", "text"],
  ["--blue-1", "--bg-4", undefined, "canvas"],
  ["--red-1", "--bg-4", "error", "canvas"],
  ["--red-1", "--bg-2", "error", "canvasRaised"],
];

// OldCord keeps its own variable names.
const oldcord: Pair[] = [
  ["--text-normal", "--primary-600", "text"],
  ["--text-muted", "--primary-600", "textFaint"],
  ["--header-secondary", "--primary-600", "textMuted"],
  ["--text-link", "--primary-600", "accentHover"],
];

const ADAPTERS: { [folder: string]: Adapter } = {
  btop: {
    files: ["stillwater.theme"],
    pairs: [
      ["main_fg", "main_bg", "text", "canvas"],
      ["inactive_fg", "main_bg", "textMuted", "canvas"],
      ["selected_fg", "selected_bg", "onAccent", "accent"],
      ["temp_end", "main_bg", "error", "canvas"],
    ],
  },
  fastfetch: { files: ["config.jsonc"], extra: ["#8ec07c"], pairs: [["keys", "=canvas", "accent"], ["red", "=canvas", "error"]] },
  ghostty: { files: ["Stillwater"], pairs: terminal("background", "foreground", "selection-background", "1", "8") },
  harbor: {
    files: ["Stillwater.harborstyle"],
    extra: ["#282c2d"],
    pairs: [
      ["--color-ink", "--color-canvas", "text", "canvas"],
      ["--color-ink-muted", "--color-surface", "textMuted", "canvasRaised"],
      ["--color-ink-muted", "--color-elevated", "textMuted"],
      ["--color-accent", "--color-canvas", "accent", "canvas"],
      ["--color-danger", "--color-canvas", "error", "canvas"],
      ["--color-danger", "--color-surface", "error", "canvasRaised"],
    ],
  },
  helix: {
    files: ["themes/stillwater.toml"],
    pairs: [
      ["text", "canvas", "text", "canvas"],
      ["text-muted", "canvas", "textMuted", "canvas"],
      ["text-muted", "canvas-overlay", "textMuted", "canvasOverlay"],
      ["text", "selection", "text", "selection"],
      ["comment", "selection", "syntax.comment", "selection"],
      ["on-accent", "accent-deep", "onAccent", "accentDeep"],
      ["accent", "canvas", "accent", "canvas"],
      ["error", "canvas", "error", "canvas"],
      ["comment", "canvas", "syntax.comment", "canvas"],
    ],
  },
  kitty: {
    files: ["Stillwater.conf"],
    pairs: [
      ...terminal("background", "foreground", "selection_background", "color1", "color8", "url_color"),
      ["inactive_tab_foreground", "inactive_tab_background", "textMuted", "canvasOverlay"],
    ],
  },
  noctalia: {
    files: ["Stillwater.json"],
    pairs: [
      ["on_surface", "surface", "text", "canvas"],
      ["on_surface_variant", "surface_container", "warm", "canvasRaised"],
      ["on_primary", "primary", "onAccent", "accent"],
      ["on_secondary", "secondary", "onAccent", "warm"],
      ["on_tertiary", "tertiary", "onAccent", "warning"],
      ["on_error", "error", "canvasOverlay", "error"],
      ["on_hover", "hover", "onAccent", "accentHover"],
      ["selection_fg", "selection_bg", "text", "selection"],
    ],
  },
  neovim: {
    files: ["colors/stillwater.lua"],
    pairs: [
      ["text", "canvas", "text", "canvas"],
      ["muted", "canvas", "textMuted", "canvas"],
      ["comment", "canvas", "syntax.comment", "canvas"],
      ["text", "selection", "text", "selection"],
      ["comment", "selection", "syntax.comment", "selection"],
      ["accent", "canvas", "accent", "canvas"],
      ["error", "canvas", "error", "canvas"],
    ],
  },
  obsidian: {
    files: ["theme.css"],
    extra: ["#2a2e2f", "#4a4543", "#5c5652", "#a89888"],
    pairs: [
      ["--text-normal", "--background-primary", "text", "canvas"],
      ["--text-muted", "--background-primary", "textMuted", "canvas"],
      ["--text-muted", "--background-secondary", "textMuted", "canvasRaised"],
      ["--text-faint", "--background-primary", "textFaint", "canvas"],
      ["--text-normal", "--text-selection", "text", "selection"],
      ["--text-accent", "--background-primary", "accent", "canvas"],
      ["--text-error", "--background-primary", "error", "canvas"],
      ["--text-error", "--background-secondary", "error", "canvasRaised"],
    ],
  },
  prism: {
    files: ["theme.json", "themeStyle.css"],
    pairs: [
      ["WindowText", "Window", "text", "canvas"],
      ["PlaceholderText", "Base", "textMuted", "canvasOverlay"],
      ["PlaceholderText", "Button", "textMuted", "canvasRaised"],
      ["HighlightedText", "Highlight", "onAccent", "accent"],
      ["Link", "Window", "accent", "canvas"],
      ["LinkVisited", "Window", "accentDeep", "canvas"],
    ],
  },
  rex: {
    files: ["stillwater.ini"],
    pairs: [
      ...terminal("background", "foreground", "terminal_selection_background", "colors[1]", "colors[8]"),
      ["text_muted_color", "surface_color", "textMuted", "canvasOverlay"],
      ["text_muted_color", "surface_hover_color", "textMuted", "canvasRaised"],
    ],
  },
  ryoku: {
    // The light scheme, and gruvbox's green and bright colors in the terminal.
    files: ["scheme.json", "stillwater.fish"],
    extra: [
      "#ffffff", "#000000", "#f4efe6", "#6a6656", "#c44c4c", "#458588", "#b16286", "#8ec07c", "#6796e6", "#fb4934", "#b8bb26", "#83a598", "#d3869b",
      "#7c6a58", "#ebe4d8", "#d5cbb8", "#c5d6da", "#689d6a", "#b57614", "#7c6f64", "#928374", "#cc241d", "#98971a", "#d79921",
    ],
    pairs: [
      ["mOnSurface", "mSurface", "text", "canvas"],
      ["mOnSurfaceVariant", "mSurfaceVariant", "textMuted", "canvasRaised"],
      ["mOnPrimary", "mPrimary", "onAccent", "accent"],
      ["mOnSecondary", "mSecondary", "text", "accentDeep"],
      ["mOnError", "mError", undefined, "error"],
      ["mError", "mSurface", "error", "canvas"],
      ["selectionFg", "selectionBg", "text", "selection"],
      ["fish_color_autosuggestion", "=canvas", "suggestion"],
      ["fish_color_comment", "=canvas", "syntax.comment"],
      ["bright>black", "mSurface", "syntax.comment", "canvas"],
    ],
  },
  spicetify: {
    files: ["color.ini"],
    extra: [...LIFT, "#000000"],
    pairs: [
      ["text", "main", "text", "canvas"],
      ["subtext", "main", "textMuted", "canvas"],
      ["subtext", "card", "textMuted", "canvasRaised"],
      ["subtext", "highlight-elevated", "textMuted"],
      ["accent", "main", "accent", "canvas"],
      ["notification-error", "main", "error", "canvas"],
    ],
  },
  spotifast: {
    files: ["stillwater.json"],
    extra: LIFT,
    pairs: [
      ["text", "window", "text", "canvas"],
      ["secondary", "surface", "textMuted", "canvasRaised"],
      ["secondary", "surface_hover", "textMuted"],
      ["text", "surface_active", "text", "selection"],
      ["secondary", "surface_active", "textMuted", "selection"],
      ["accent", "window", "accent", "canvas"],
      ["danger", "window", "error", "canvas"],
      ["danger", "surface", "error", "canvasRaised"],
    ],
  },
  starship: {
    files: ["starship.toml"],
    pairs: [
      ["dir_fg", "dir_bg", "warm", "canvasRaised"],
      ["git_fg", "git_bg", "accent", "canvasOverlay"],
      ["time_fg", "time_bg", "warning", "border"],
      ["crimson", "dir_bg", "error", "canvasRaised"],
    ],
  },
  sublime: {
    files: ["Stillwater.sublime-color-scheme"],
    pairs: [
      ["foreground", "background", "text", "canvas"],
      ["gutter_foreground", "gutter", "textMuted", "canvas"],
      ["foreground", "selection", "text", "selection"],
      ["=syntax.comment", "background", undefined, "canvas"],
      ["=syntax.comment", "selection", undefined, "selection"],
      ["find_highlight_foreground", "find_highlight", "text", "accentDeep"],
      ["accent", "background", "accent", "canvas"],
      ["misspelling", "background", "error", "canvas"],
    ],
  },
  t3: {
    // Raised surfaces, tinted alert surfaces and the light theme, from roles.ts.
    files: ["stillwater.json"],
    extra: [
      ...LIFT, "#282c2d", "#262a2b", "#3a2424", "#3a3424", "#5c4f2a", "#f4efe6", "#ebe4d8", "#6a6656", "#d5cbb8", "#e6dfd2", "#dce8ea", "#c5d6da",
      "#ffffff", "#5c584c", "#c44c4c", "#7a2020", "#f4e4e4", "#b57614", "#7f5a23", "#f4ead4", "#1d3a40", "#e8cf7a", "#c98a1e",
    ],
    pairs: [
      ["text", "canvas", "text", "canvas"],
      ["textMuted", "canvas", "textMuted", "canvas"],
      ["textMuted", "surface", "textMuted", "canvasRaised"],
      ["textMuted", "surfaceRaised", "textMuted"],
      ["textMuted", "sidebarRowSelected", "textMuted"],
      ["terminalForeground", "terminalSelection", "text", "selection"],
      ["accent", "canvas", "accent", "canvas"],
      ["error", "canvas", "error", "canvas"],
      ["error", "surface", "error", "canvasRaised"],
      ["error", "errorSurface", "error"],
      ["errorForeground", "errorSurface", "syntax.variable"],
    ],
  },
  vencord: {
    files: ["base", "midnight", "system24", "surcord", "oldcord"].map((base) => `${base}/Stillwater.theme.css`),
    extra: [...LIFT, ...DISCORD, ...DISCORD_ICONS, "#000011", "#2a2e2f", "#4c95a2"],
    pairs: discord,
  },
  voltius: {
    files: ["stillwater.json"],
    pairs: [
      ["textPrimary", "bgBase", "text", "canvas"],
      ["textMuted", "bgCard", "textMuted", "canvasRaised"],
      ["textDim", "bgBase", "syntax.comment", "canvas"],
      ["textDim", "bgCard", "syntax.comment", "canvasRaised"],
      ["foreground", "selectionBackground", "text", "selection"],
      ["accent", "bgBase", "accent", "canvas"],
      ["statusError", "bgBase", "error", "canvas"],
      ["statusError", "bgCard", "error", "canvasRaised"],
      ["brightBlack", "bgBase", "syntax.comment", "canvas"],
    ],
  },
  vscode: {
    // Rebuilt from the feppz theme by build.ts, whose shades outside hexMap stay as they are.
    files: ["themes/stillwater-color-theme.json"],
    extra: ["*"],
    pairs: [
      ["editor.foreground", "editor.background", "textMuted", "canvas"],
      ["sideBar.foreground", "sideBar.background", "textMuted", "canvas"],
      ["statusBar.foreground", "statusBar.background", "text", "canvas"],
      ["=syntax.variable", "editor.selectionBackground"],
      ["=syntax.comment", "editor.selectionBackground"],
      ["editorLineNumber.foreground", "editor.background", "textFaint", "canvas"],
      ["gitDecoration.ignoredResourceForeground", "sideBar.background", undefined, "canvas"],
      ["gitDecoration.deletedResourceForeground", "sideBar.background", "deletedFile", "canvas"],
      ["textLink.foreground", "editor.background", undefined, "canvas"],
      ["list.errorForeground", "sideBar.background", undefined, "canvas"],
      ["terminal.ansiBrightBlack", "terminal.background", "syntax.comment", "canvas"],
    ],
  },
  "windows-terminal": { files: ["stillwater.json"], pairs: terminal("background", "foreground", "selectionBackground", "red", "brightBlack") },
  zed: {
    // The last four are dim terminal colors.
    files: ["themes/stillwater.json"],
    extra: [...LIFT, "#000000", "#3a2424", "#3a4a24", "#3a3424", "#3a2a4a"],
    pairs: [
      ["text", "background", "text", "canvas"],
      ["text.muted", "surface.background", "textMuted", "canvasRaised"],
      ["text.muted", "element.selected", "textMuted"],
      ["editor.foreground", "selection", "text", "selection"],
      ["text.accent", "background", "accent", "canvas"],
      ["error", "background", "error", "canvas"],
      ["error", "surface.background", "error", "canvasRaised"],
      ["terminal.ansi.bright_black", "terminal.background", "syntax.comment", "canvas"],
    ],
  },
};

// Every way an adapter writes a color: #hex, bare hex in .ini and .fish, and 38;2;r;g;b.
function colors(file: string, text: string): { hex: string; line: number }[] {
  const bare = /\.(ini|fish)$/.test(file) ? /(?:=\s*|\s|=)([0-9a-f]{6})\b/gi : null;
  return text.split("\n").flatMap((row, i) => {
    const found = [...row.matchAll(/#([0-9a-f]{8}|[0-9a-f]{6}|[0-9a-f]{3})\b/gi)].map((m) => (m[1].length === 3 ? [...m[1]].map((c) => c + c).join("") : m[1].slice(0, 6)));
    if (bare) found.push(...[...row.matchAll(bare)].map((m) => m[1]));
    found.push(...[...row.matchAll(/[34]8;2;(\d+);(\d+);(\d+)/g)].map((m) => m.slice(1).map((n) => Number(n).toString(16).padStart(2, "0")).join("")));
    return found.map((hex) => ({ hex: `#${hex.toLowerCase()}`, line: i + 1 }));
  });
}

type Color = { hex: string; alpha: number; at: string };

// Reads the color of a key, as each app's format writes it. "=name" is a palette color, and "bright>black" is black in the first bright object.
function read(files: [string, string][], key: string): Color {
  if (key.startsWith("=")) return { hex: named.get(key.slice(1))!, alpha: 1, at: "palette.json" };
  const name = key.replace(/[.[\]$]/g, "\\$&").replace(">", String.raw`"\s*:\s*\{[^}]*"`);
  const re = new RegExp(String.raw`(?:^|[\s"\[=])${name}(?:["\]]*)\s*[:= ]\s*["]?(?:#?([0-9a-f]{6})([0-9a-f]{2})?\b|38;2;(\d+);(\d+);(\d+)|var\((--[\w-]+)\))`, "im");
  for (const [file, text] of files) {
    const m = text.match(re);
    if (!m) continue;
    if (m[6]) return read(files, m[6]);
    const hex = m[1] ?? m.slice(3, 6).map((n) => Number(n).toString(16).padStart(2, "0")).join("");
    const line = text.slice(0, m.index! + m[0].length).split("\n").length;
    return { hex: `#${hex.toLowerCase()}`, alpha: m[2] ? parseInt(m[2], 16) / 255 : 1, at: `${file}:${line}` };
  }
  throw new Error(`${files.map(([file]) => file).join(", ")}: no color for ${key}`);
}

const rgb = (hex: string) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
const toHex = (parts: number[]) => `#${parts.map((n) => Math.round(n).toString(16).padStart(2, "0")).join("")}`;
const mix = (a: string, b: string, share: number) => toHex(rgb(a).map((n, i) => n * share + rgb(b)[i] * (1 - share)));

function luminance(hex: string): number {
  const [r, g, b] = rgb(hex).map((n) => (n / 255 <= 0.04045 ? n / 255 / 12.92 : ((n / 255 + 0.055) / 1.055) ** 2.4));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function ratio(a: string, b: string): number {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (hi + 0.05) / (lo + 0.05);
}

// The nearest tint of the ink that reaches 4.5:1, toward white on a dark surface and black on a light one.
function propose(ink: string, surface: string): string {
  const end = ratio("#ffffff", surface) > ratio("#000000", surface) ? "#ffffff" : "#000000";
  for (let share = 0.99; share > 0; share -= 0.01) if (ratio(mix(ink, end, share), surface) >= 4.5) return mix(ink, end, share);
  return end;
}

const problems: string[] = [];
const low = new Map<string, { ratio: number; propose: string; where: string[] }>();

for (const folder of readdirSync(ROOT, { withFileTypes: true })) {
  if (folder.isDirectory() && existsSync(join(ROOT, folder.name, "install.sh")) && !ADAPTERS[folder.name]) {
    problems.push(`${folder.name} has an installer but no entry in ADAPTERS in colors.ts`);
  }
}

for (const [folder, { files, extra = [], pairs }] of Object.entries(ADAPTERS)) {
  const texts = files.map((file): [string, string] => [`${folder}/${file}`, readFileSync(join(ROOT, folder, file), "utf8").replace(/\r\n/g, "\n")]);
  const seen = new Set<string>();
  const roles = new Set(pairs.map(([, , inkName]) => ROLES[inkName ?? ""]));
  for (const [file, text] of texts) {
    for (const { hex, line } of colors(file, text)) {
      seen.add(hex);
      if (hexMap[hex.slice(1)]) problems.push(`${file}:${line} has ${hex}, which hexMap in palette.json replaces with #${hexMap[hex.slice(1)]}`);
      if (!inPalette.has(hex) && !roles.has(hex) && !extra.includes(hex) && !extra.includes("*")) problems.push(`${file}:${line} has ${hex}, which is not in palette.json`);
    }
  }
  for (const hex of extra) if (hex !== "*" && !seen.has(hex)) problems.push(`${folder} no longer uses ${hex}. Remove it from colors.ts`);

  // Scopes under regions.* fade code and comments together, and no grammar VS Code ships has them.
  if (folder === "vscode") {
    const [file, text] = texts[0];
    const canvas = named.get("canvas")!;
    const least = ratio(named.get("textFaint")!, canvas);
    const { tokenColors } = JSON.parse(text.replace(/,(?=\s*[}\]])/g, "")) as { tokenColors: { scope?: string | string[]; settings: { foreground?: string } }[] };
    let checked = 0;
    for (const { scope = [], settings } of tokenColors) {
      const scopes = (Array.isArray(scope) ? scope : scope.split(",")).map((s) => s.trim());
      const comment = scopes.find((s) => /\bcomment\b/.test(s) && !s.startsWith("regions."));
      if (!comment || !settings.foreground) continue;
      checked++;
      const alpha = settings.foreground.length > 7 ? parseInt(settings.foreground.slice(7), 16) / 255 : 1;
      const got = ratio(mix(settings.foreground.slice(0, 7), canvas, alpha), canvas);
      if (got < least) problems.push(`${file} has ${comment} in ${settings.foreground} at ${got.toFixed(2)}:1. Comments need the ${least.toFixed(2)}:1 of the line numbers`);
    }
    if (checked === 0) problems.push(`${file} has no rule that colors comments`);
  }

  // T3's metadata repeats canvas and accent above the roles the app paints with. Blank it, so lines keep their numbers.
  if (folder === "t3") texts[0][1] = texts[0][1].replace(/^[\s\S]*?(?="colors": \{)/, (above) => above.replace(/[^\n]/g, ""));

  // Discord bases are separate themes. The files of any other adapter are read as one.
  for (const group of folder === "vencord" ? texts.map((t) => [t]) : [texts]) {
    for (const [inkKey, surfaceKey, inkName, surfaceName] of group[0][0].includes("oldcord") ? oldcord : pairs) {
      const ink = read(group, inkKey);
      const surface = read(group, surfaceKey);
      for (const [key, color, name] of [[inkKey, ink, inkName], [surfaceKey, surface, surfaceName]] as const) {
        if (name && color.hex !== expected(name)) problems.push(`${color.at} ${key} is ${color.hex}, but ${name} in ${named.has(name) ? "palette.json" : "colors.ts"} is ${expected(name)}`);
      }
      const canvas = named.get("canvas")!;
      const back = mix(surface.hex, canvas, surface.alpha);
      const front = mix(ink.hex, back, ink.alpha);
      const got = ratio(front, back);
      if (got < 4.5) {
        const id = `${front} on ${back}`;
        const entry = low.get(id) ?? { ratio: got, propose: propose(front, back), where: [] };
        entry.where.push(`${folder === "vencord" ? group[0][0].split("/")[1] : folder} ${inkKey} on ${surfaceKey}`);
        low.set(id, entry);
      }
    }
  }
}

if (process.argv.includes("--contrast")) {
  for (const [id, { ratio: got, propose: better, where }] of [...low].sort((a, b) => a[1].ratio - b[1].ratio)) {
    console.log(`${got.toFixed(2)}  ${id}  try ${better}\n      ${where.join("\n      ")}`);
  }
}
if (problems.length > 0) {
  console.error(`${problems.join("\n")}\nUse the value from palette.json. A shade the palette does not name goes in ADAPTERS in colors.ts.`);
  process.exit(1);
}
console.log(`${Object.keys(ADAPTERS).length} adapters match palette.json`);
