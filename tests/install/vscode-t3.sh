#!/usr/bin/env bash
# VS Code and T3 Code.
# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

settings="$TMP/$(app_dir Code)/User/settings.json"
mkdir -p "$TMP/.vscode/extensions" "${settings%/*}"
printf '{"kayzel.stillwater-theme-%s":true}\n' "$version" >"$TMP/.vscode/extensions/.obsolete"
printf '%s\n' '[]' >"$TMP/.vscode/extensions/extensions.json"
feppz='{
    "workbench.colorTheme": "feppz!"
}'
printf '%s\n' "$feppz" >"$settings"
out="$("$BASH_EXE" "$ROOT/install.sh" vscode)"
printf '%s\n' "$out" | grep -q 'Installed Visual Studio Code.' || fail "should install VS Code"
[[ -f "$TMP/.vscode/extensions/kayzel.stillwater-theme-$version/package.json" ]] || fail "VS Code extension files missing"
grep -q 'kayzel.stillwater-theme' "$TMP/.vscode/extensions/extensions.json" || fail "VS Code should register Stillwater in extensions.json"
if grep -qF "kayzel.stillwater-theme-$version\":true" "$TMP/.vscode/extensions/.obsolete"; then
  fail "VS Code should un-obsolete Stillwater"
fi
grep -q '"workbench.colorTheme": "Stillwater"' "$settings" || fail "VS Code should switch workbench.colorTheme to Stillwater"

mkdir -p "$TMP/.t3/userdata/themes"
printf 'rollback' >"$TMP/.t3/userdata/themes/stillwater-observatory.json"
out="$("$BASH_EXE" "$ROOT/install.sh" t3)"
printf '%s\n' "$out" | grep -q 'Installed T3 Code.' || fail "should install T3"
cmp -s "$ROOT/t3/stillwater.json" "$TMP/.t3/userdata/themes/stillwater.json" || fail "T3 theme should be copied as is"
grep -q -- "--stillwater-canvas" "$TMP/.t3/userdata/themes/stillwater.json" || fail "T3 theme should carry the palette CSS"
[[ "$(cat "$TMP/.t3/userdata/themes/stillwater-observatory.json")" == rollback ]] || fail "T3 install should leave the rollback theme alone"
printf '%s\n' "$out" | grep -q 'Select Stillwater in T3 Code.' || fail "T3 next step"
list="$("$BASH_EXE" "$ROOT/install.sh" --list t3)"
printf '%s\n' "$list" | grep -E -q 'T3 Code[[:space:]]+found[[:space:]]+current' || fail "matching T3 theme file should be current"
printf 'x' >>"$TMP/.t3/userdata/themes/stillwater.json"
list="$("$BASH_EXE" "$ROOT/install.sh" --list t3)"
printf '%s\n' "$list" | grep -E -q 'T3 Code[[:space:]]+found[[:space:]]+update' || fail "edited T3 theme should show update"
