#!/usr/bin/env bash
# The adapters that need one install each.
# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

obsidian="$TMP/$(app_dir obsidian)"
prism="$TMP/$(app_dir prism)"
btop="$TMP/$(app_dir btop)"
terminal="$TMP/$(app_dir windows-terminal)"
mkdir -p "$obsidian" "$TMP/vault/.obsidian"
printf '%s\n' '{"vaults":{"t":{"path":"'"$TMP"'/vault"}}}' >"$obsidian/obsidian.json"
out="$("$BASH_EXE" "$ROOT/install.sh" obsidian)"
printf '%s\n' "$out" | grep -q 'Installed Obsidian.' || fail "should install Obsidian"
[[ -f "$TMP/vault/.obsidian/themes/Stillwater/theme.css" ]] || fail "Obsidian theme.css missing"
[[ -f "$TMP/vault/.obsidian/themes/Stillwater/manifest.json" ]] || fail "Obsidian manifest missing"
grep -q '"cssTheme": "Stillwater"' "$TMP/vault/.obsidian/appearance.json" || fail "Obsidian should select Stillwater"
grep -q "#5aa8b4" "$TMP/vault/.obsidian/themes/Stillwater/theme.css" || fail "Obsidian theme should map Stillwater accent"
list="$("$BASH_EXE" "$ROOT/install.sh" --list obsidian)"
printf '%s\n' "$list" | grep -E -q 'Obsidian[[:space:]]+found[[:space:]]+current' || fail "installed Obsidian should be current"

mkdir -p "$prism"
out="$("$BASH_EXE" "$ROOT/install.sh" prism)"
printf '%s\n' "$out" | grep -q 'Installed Prism Launcher.' || fail "should install Prism Launcher"
[[ -f "$prism/themes/Stillwater/theme.json" ]] || fail "Prism theme.json missing"
[[ -f "$prism/themes/Stillwater/themeStyle.css" ]] || fail "Prism themeStyle.css missing"
grep -q '"widgets": "windows11"' "$prism/themes/Stillwater/theme.json" || fail "Prism should use the Windows 11 widget style"
grep -q "#5aa8b4" "$prism/themes/Stillwater/theme.json" || fail "Prism theme should map Stillwater accent"

rex="$TMP/$(app_dir rex)"
mkdir -p "$rex"
printf '%s\n' '# Rex config' '# use_system_accent_color  = true' '# dark_theme_color_palette  = default_dark' '[server]' 'tailscale_enabled = true' >"$rex/config.ini"
out="$("$BASH_EXE" "$ROOT/install.sh" rex)"
printf '%s\n' "$out" | grep -q 'Installed Rex.' || fail "should install Rex"
"$BASH_EXE" "$ROOT/install.sh" rex >/dev/null
grep -q "#5aa8b4" "$rex/palettes/stillwater.ini" || fail "Rex palette should map Stillwater accent"
[[ "$(grep -c '^dark_theme_color_palette = stillwater$' "$rex/config.ini")" == 1 ]] || fail "Rex should select Stillwater once"
grep -q '^use_system_accent_color = false$' "$rex/config.ini" || fail "Rex should turn off the Windows accent"
[[ "$(sed -n '6p' "$rex/config.ini")" == '[server]' ]] || fail "Rex keys should stay in the global section"
grep -q '^tailscale_enabled = true$' "$rex/config.ini" || fail "Rex should keep the user's settings"
printf '%s\n' '[server]' 'tailscale_enabled = true' >"$rex/config.ini"
"$BASH_EXE" "$ROOT/install.sh" rex >/dev/null
[[ "$(head -n 1 "$rex/config.ini")" == 'dark_theme_color_palette = stillwater' ]] || fail "Rex should add missing keys before the first section"

mkdir -p "$btop"
printf '%s\n' 'color_theme = "Default"' >"$btop/btop.conf"
out="$("$BASH_EXE" "$ROOT/install.sh" btop)"
printf '%s\n' "$out" | grep -q 'Installed btop.' || fail "should install btop"
[[ -f "$btop/themes/stillwater.theme" ]] || fail "btop theme missing"
grep -q 'color_theme = "stillwater"' "$btop/btop.conf" || fail "btop.conf should set stillwater"
grep -q "#5aa8b4" "$btop/themes/stillwater.theme" || fail "btop theme should map Stillwater accent"
mkdir -p "$TMP/.config/fastfetch"
printf '%s\n' '{ "logo": { "type": "kitty-direct" } }' >"$TMP/.config/fastfetch/config.jsonc"
out="$("$BASH_EXE" "$ROOT/install.sh" fastfetch)"
printf '%s\n' "$out" | grep -q 'Installed fastfetch.' || fail "should install fastfetch"
grep -q 'Stillwater fastfetch' "$TMP/.config/fastfetch/config.jsonc" || fail "fastfetch config missing"
grep -q 'kitty-direct' "$TMP/.config/fastfetch/config.jsonc.bak" || fail "fastfetch should keep the replaced config"
grep -q '38;2;90;168;180' "$TMP/.config/fastfetch/config.jsonc" || fail "fastfetch keys should use Stillwater accent"

mkdir -p "$terminal"
out="$("$BASH_EXE" "$ROOT/install.sh" windows-terminal)"
printf '%s\n' "$out" | grep -q 'Installed Windows Terminal.' || fail "should install Windows Terminal"
[[ -f "$terminal/Fragments/Stillwater/stillwater.json" ]] || fail "Windows Terminal fragment missing"
grep -q '5AA8B4' "$terminal/Fragments/Stillwater/stillwater.json" || fail "Windows Terminal scheme should map Stillwater accent"

# PowerShell and its Documents folder do not mean Starship is there.
mkdir -p "$TMP/Documents/PowerShell/Modules"
printf '%s\n' 'Set-Alias ll ls' >"$TMP/Documents/PowerShell/Microsoft.PowerShell_profile.ps1"
starship_app() { "$BASH_EXE" "$ROOT/starship/install.sh" status | cut -d'|' -f3; }
[[ "$(starship_app)" == skip ]] || fail "a PowerShell profile without Starship should skip Starship"
printf '%s\n' 'Invoke-Expression (&starship init powershell)' >"$TMP/Documents/PowerShell/Microsoft.PowerShell_profile.ps1"
[[ "$(starship_app)" == found ]] || fail "a PowerShell profile that starts Starship should count"
rm "$TMP/Documents/PowerShell/Microsoft.PowerShell_profile.ps1"
printf '%s\n' 'add_newline = true' >"$TMP/.config/starship.toml"
[[ "$(starship_app)" == found ]] || fail "a starship.toml should count as Starship"
moved="$(
  unset STILLWATER_HOME
  stillwater_platform() { echo windows; }
  cygpath() { [[ "$*" == "-u --folder 5" ]] && echo /moved/Documents; }
  stillwater_documents
)"
[[ "$moved" == /moved/Documents ]] || fail "a moved Documents folder should be used: $moved"
out="$("$BASH_EXE" "$ROOT/install.sh" starship)"
printf '%s\n' "$out" | grep -q 'Installed Starship.' || fail "should install Starship"
[[ -f "$TMP/.config/starship.toml" ]] || fail "starship.toml missing"
[[ -f "$TMP/Documents/PowerShell/Microsoft.PowerShell_profile.ps1" ]] || fail "PowerShell profile missing"
grep -q '#5aa8b4' "$TMP/.config/starship.toml" || fail "starship.toml should map Stillwater accent"
grep -q 'starship init powershell' "$TMP/Documents/PowerShell/Microsoft.PowerShell_profile.ps1" || fail "PowerShell profile should init starship"
grep -q 'fastfetch' "$TMP/Documents/PowerShell/Microsoft.PowerShell_profile.ps1" || fail "PowerShell profile should run fastfetch"
grep -q 'STILLWATER_FETCHED' "$TMP/Documents/PowerShell/Microsoft.PowerShell_profile.ps1" || fail "fetch should run once per terminal"
grep -q 'GetCommandLineArgs' "$TMP/Documents/PowerShell/Microsoft.PowerShell_profile.ps1" || fail "neofetch should skip scripted pwsh launches"
printf '%s\n' "$out" | grep -q 'Open a new PowerShell tab.' || fail "Starship next step"

spotifast_cfg="$TMP/$(app_dir spotifast)"
mkdir -p "$spotifast_cfg"
printf '%s\n' '{
  "volume": 37,
  "custom_theme": null
}' >"$spotifast_cfg/settings.json"
out="$("$BASH_EXE" "$ROOT/install.sh" spotifast)"
printf '%s\n' "$out" | grep -q 'Installed Spotifast.' || fail "should install Spotifast"
[[ -f "$spotifast_cfg/themes/stillwater.json" ]] || fail "Spotifast theme missing"
grep -q '#5aa8b4' "$spotifast_cfg/themes/stillwater.json" || fail "Spotifast theme should map Stillwater accent"
grep -q '"window": "#1d2021"' "$spotifast_cfg/themes/stillwater.json" || fail "Spotifast theme should map Stillwater canvas"
grep -q '"custom_theme": "stillwater.json"' "$spotifast_cfg/settings.json" || fail "Spotifast settings should select stillwater.json"
grep -q '"volume": 37' "$spotifast_cfg/settings.json" || fail "Spotifast settings should keep other preferences"
if grep -q '"version"' "$spotifast_cfg/themes/stillwater.json"; then fail "Spotifast palette files reject unknown fields"; fi

harbor_data="$TMP/$(app_dir harbor)"
mkdir -p "$harbor_data"
out="$("$BASH_EXE" "$ROOT/install.sh" harbor)"
printf '%s\n' "$out" | grep -q 'Installed Harbor.' || fail "should install Harbor"
[[ -f "$harbor_data/themes/Stillwater.harborstyle" ]] || fail "Harbor theme missing"
grep -q '#5aa8b4' "$harbor_data/themes/Stillwater.harborstyle" || fail "Harbor theme should map Stillwater accent"
grep -q '#1d2021' "$harbor_data/themes/Stillwater.harborstyle" || fail "Harbor theme should map Stillwater canvas"
grep -q 'name: Stillwater' "$harbor_data/themes/Stillwater.harborstyle" || fail "Harbor theme should be named Stillwater"
grep -q 'layout: sidebar' "$harbor_data/themes/Stillwater.harborstyle" || fail "Harbor theme should use the sidebar layout"
printf '%s\n' "$out" | grep -q 'Import Stillwater.harborstyle' || fail "Harbor next step"

# An adapter run on its own, without install.sh exporting STILLWATER_ROOT, finds the repo itself.
out="$(env -u STILLWATER_ROOT "$BASH_EXE" "$ROOT/t3/install.sh" status 2>&1)" || fail "t3/install.sh status run directly exited non-zero: $out"
if printf '%s\n' "$out" | grep -q 'unbound variable'; then fail "t3/install.sh status run directly: $out"; fi

if [[ "$OS" == linux ]]; then
  printf '#!/usr/bin/env bash\n: >"%s/ipc"\n' "$TMP" >"$TMP/bin/noctalia"
  chmod +x "$TMP/bin/noctalia"
  palette="$TMP/$(app_dir noctalia)/palettes/Stillwater.json"
  mkdir -p "${palette%/*}"
  printf '%s\n' '{"dark":{}}' >"$palette"
  "$BASH_EXE" "$ROOT/install.sh" --dry-run noctalia >/dev/null
  grep -qx '{"dark":{}}' "$palette" || fail "Noctalia dry run changed the palette"
  "$BASH_EXE" "$ROOT/install.sh" noctalia >/dev/null
  grep -qx '{"dark":{}}' "$palette.bak" || fail "Noctalia should keep the original palette"
  [[ ! -e "$TMP/ipc" ]] || fail "Noctalia should not contact the live shell from a test home"
  "$NODE" - "$palette" "$ROOT/palette.json" <<'JS'
const assert = require("node:assert/strict");
const {version, palette} = require(process.argv[3]);
const theme = require(process.argv[2]);
assert.equal(theme.version, 2);
assert.equal(theme.stillwater.version, version);
assert.equal(theme.dark.primary, palette.accent);
assert.equal(theme.dark.on_primary, palette.onAccent);
assert.equal(theme.dark.surface, palette.canvas);
assert.equal(theme.dark.on_surface, palette.text);
JS
fi
