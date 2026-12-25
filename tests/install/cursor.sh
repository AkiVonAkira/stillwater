#!/usr/bin/env bash
# --list, --dry-run, --all and named installs, on Cursor.
# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

list="$("$BASH_EXE" "$ROOT/install.sh" --list)"
printf '%s\n' "$list" | grep -q 'Stillwater' || fail "missing OS header"
printf '%s\n' "$list" | grep -qF "$version" || fail "list should show version"
printf '%s\n' "$list" | grep -q 'Cursor' || fail "missing Cursor row"
printf '%s\n' "$list" | grep -E -q 'Cursor[[:space:]]+skip' || fail "empty home should skip Cursor"
printf '%s\n' "$list" | grep -E -q 'Spotifast[[:space:]]+skip' || fail "empty home should skip Spotifast"
printf '%s\n' "$list" | grep -E -q 'Harbor[[:space:]]+skip' || fail "empty home should skip Harbor"
printf '%s\n' "$list" | grep -E -q 'Starship[[:space:]]+skip' || fail "empty home should skip Starship"
printf '%s\n' "$list" | grep -E -q 'Visual Studio Code[[:space:]]+skip' || fail "empty home should skip VS Code"
code_n="$(printf '%s\n' "$list" | grep -n 'Code - OSS' | head -n 1 | cut -d: -f1)"
cursor_n="$(printf '%s\n' "$list" | grep -n 'Cursor' | head -n 1 | cut -d: -f1)"
[[ "$code_n" -lt "$cursor_n" ]] || fail "missing apps should sort by name"

if err="$("$BASH_EXE" "$ROOT/install.sh" </dev/null 2>&1)"; then
  fail "bare install without a terminal should fail"
fi
printf '%s\n' "$err" | grep -q -- '--all' || fail "bare install should mention --all"

mkdir -p "$TMP/.cursor"
list="$("$BASH_EXE" "$ROOT/install.sh" --list)"
printf '%s\n' "$list" | grep -E -q 'Cursor[[:space:]]+found[[:space:]]+none' || fail "found Cursor should need install"
printf '%s\n' "$list" | grep -E -q 'Visual Studio Code[[:space:]]+skip[[:space:]]+none' || fail "VS Code should stay skipped"
cursor_n="$(printf '%s\n' "$list" | grep -n 'Cursor' | head -n 1 | cut -d: -f1)"
code_n="$(printf '%s\n' "$list" | grep -n 'Code - OSS' | head -n 1 | cut -d: -f1)"
[[ "$cursor_n" -lt "$code_n" ]] || fail "found apps should sort above missing ones"

out="$("$BASH_EXE" "$ROOT/install.sh" --dry-run cursor 2>&1)"
printf '%s\n' "$out" | grep -q 'Would install Cursor.' || fail "dry-run should install found Cursor"
printf '%s\n' "$out" | grep -q 'Skipped Visual Studio Code' && fail "dry-run cursor should not mention skipped VS Code"
printf '%s\n' "$out" | grep -q 'would copy' && fail "dry-run should not leak copy noise"
printf '%s\n' "$out" | grep -q 'would register' && fail "dry-run should not leak register noise"
printf '%s\n' "$out" | grep -q 'Color Theme' || fail "dry-run should show Cursor next step"
[[ ! -d "$TMP/.cursor/extensions" ]] || fail "dry-run must not create Cursor dest"

out="$("$BASH_EXE" "$ROOT/install.sh" --all)"
printf '%s\n' "$out" | grep -q 'Installed Cursor.' || fail "--all should install found Cursor"
printf '%s\n' "$out" | grep -q 'Skipped Visual Studio Code' && fail "--all should not list every skipped app"
printf '%s\n' "$out" | grep -q 'Color Theme' || fail "--all should show Cursor next step"
printf '%s\n' "$out" | grep -E -q 'Installed [1-9]' || fail "--all should summarize skipped apps"
printf '%s\n' "$out" | grep -q ' -> ' && fail "install status should not dump dest paths"
[[ -f "$TMP/.cursor/extensions/kayzel.stillwater-theme-$version/package.json" ]] || fail "Cursor extension files missing"
grep -q 'kayzel.stillwater-theme' "$TMP/.cursor/extensions/extensions.json" || fail "Cursor should register Stillwater in extensions.json"
list="$("$BASH_EXE" "$ROOT/install.sh" --list cursor)"
row="$(printf '%s\n' "$list" | grep -E 'Cursor[[:space:]]+found')"
printf '%s\n' "$row" | grep -E -q 'found[[:space:]]+current' || fail "installed Cursor should be current"
if printf '%s\n' "$row" | grep -E -q "found[[:space:]]+current[[:space:]]+$version_re"; then
  fail "current Cursor should not repeat the shared version"
fi
printf '%s\n' "$row" | grep -q '.cursor/extensions' || fail "list should show Cursor dest"

pkg="$TMP/.cursor/extensions/kayzel.stillwater-theme-$version/package.json"
printf '\n' >>"$pkg"
list="$("$BASH_EXE" "$ROOT/install.sh" --list cursor)"
printf '%s\n' "$list" | grep -E -q 'Cursor[[:space:]]+found[[:space:]]+update[[:space:]]+Modified' || fail "edited Cursor theme should show update"
"$BASH_EXE" "$ROOT/install.sh" cursor >/dev/null
list="$("$BASH_EXE" "$ROOT/install.sh" --list cursor)"
printf '%s\n' "$list" | grep -E -q 'Cursor[[:space:]]+found[[:space:]]+current' || fail "reinstall should bring Cursor current"

old_ext="$TMP/.cursor/extensions/kayzel.stillwater-theme-0.9.0"
mv "$TMP/.cursor/extensions/kayzel.stillwater-theme-$version" "$old_ext"
sed "s/\"version\": \"$version\"/\"version\": \"0.9.0\"/" "$ROOT/vscode/package.json" >"$old_ext/package.json"
list="$("$BASH_EXE" "$ROOT/install.sh" --list cursor)"
printf '%s\n' "$list" | grep -E -q 'Cursor[[:space:]]+found[[:space:]]+current' || fail "an older Cursor install that differs only in its version stamp should be current"
rm -rf "$old_ext"
mkdir -p "$old_ext"
list="$("$BASH_EXE" "$ROOT/install.sh" --list cursor)"
printf '%s\n' "$list" | grep -E -q "Cursor[[:space:]]+found[[:space:]]+update[[:space:]]+0\.9\.0 to $version_re" || fail "old Cursor theme should show version update"
"$BASH_EXE" "$ROOT/install.sh" cursor >/dev/null

out="$("$BASH_EXE" "$ROOT/install.sh" cursor vscode)"
printf '%s\n' "$out" | grep -q 'Installed Cursor.' || fail "should install Cursor"
printf '%s\n' "$out" | grep -q 'Skipped Visual Studio Code' || fail "should skip VS Code"
