#!/usr/bin/env bash
# What --list says about an older or changed Discord theme, and Equicord beside Vencord.
# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

vencord="$TMP/$(app_dir Vencord)"
vesktop="$TMP/$(app_dir vesktop)"
equibop="$TMP/$(app_dir equibop)"
mkdir -p "$vencord"
printf '%s\n' '{}' >"$vencord/settings.json"
mkdir -p "$vesktop"
printf '%s\n' '{}' >"$vesktop/settings.json"
theme="$vesktop/themes/Stillwater.theme.css"
"$BASH_EXE" "$ROOT/install.sh" vencord >/dev/null
tmpcss="$(mktemp)"
sed "s/@version $version/@version 0.9.0/" "$theme" >"$tmpcss"
mv "$tmpcss" "$theme"
vencord_theme="$vencord/themes/Stillwater.theme.css"
if [[ -f "$vencord_theme" ]]; then
  sed "s/@version $version/@version 0.9.0/" "$vencord_theme" >"$tmpcss"
  mv "$tmpcss" "$vencord_theme"
fi
list="$("$BASH_EXE" "$ROOT/install.sh" --list vencord equicord)"
printf '%s\n' "$list" | grep -E -q 'Vencord / Vesktop[[:space:]]+found[[:space:]]+current' || fail "a Vencord theme that differs only in its version stamp should be current"
printf '%s\n' '.stale { color: red; }' >>"$theme"
list="$("$BASH_EXE" "$ROOT/install.sh" --list vencord equicord)"
printf '%s\n' "$list" | grep -E -q "Vencord / Vesktop[[:space:]]+found[[:space:]]+update[[:space:]]+0\.9\.0 to $version_re" || fail "old Vencord stamp should show version update"
"$BASH_EXE" "$ROOT/install.sh" vencord >/dev/null
list="$("$BASH_EXE" "$ROOT/install.sh" --list vencord equicord)"
printf '%s\n' "$list" | grep -E -q 'Vencord / Vesktop[[:space:]]+found[[:space:]]+current[[:space:]]+midnight' || fail "Vencord should default to the Midnight base"

mkdir -p "$equibop"
printf '%s\n' '{}' >"$equibop/settings.json"
out="$("$BASH_EXE" "$ROOT/install.sh" vencord)"
printf '%s\n' "$out" | grep -q 'Installed Vencord' || fail "reinstall Vencord should still work"
[[ ! -f "$equibop/themes/Stillwater.theme.css" ]] || fail "Vencord install should not write Equibop"
out="$("$BASH_EXE" "$ROOT/install.sh" equicord)"
printf '%s\n' "$out" | grep -q 'Installed Equibop' || fail "should install Equibop on the Equicord picker"
[[ -f "$equibop/themes/Stillwater.theme.css" ]] || fail "Equicord theme missing"
list="$("$BASH_EXE" "$ROOT/install.sh" --list vencord equicord)"
printf '%s\n' "$list" | grep -E -q 'Equibop[[:space:]]+found[[:space:]]+current' || fail "installed Equibop should be its own row"
printf '%s\n' "$out" | grep -q 'Enable Stillwater in Equicord themes.' || fail "Equicord next step"
