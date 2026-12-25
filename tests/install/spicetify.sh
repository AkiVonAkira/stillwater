#!/usr/bin/env bash
# Spicetify and its base themes.
# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

spicetify="$TMP/$(app_dir spicetify)"
mkdir -p "$spicetify"
out="$("$BASH_EXE" "$ROOT/install.sh" spicetify)"
printf '%s\n' "$out" | grep -q 'Installed Spicetify.' || fail "should install Spicetify"
printf '%s\n' "$out" | grep -q 'Restart Spotify.' || fail "Spicetify should tell you to restart Spotify"
printf '%s\n' "$out" | grep -qi 'spicetify apply' && fail "should not print spicetify apply output"
dest="$spicetify/Themes/stillwater"
[[ -f "$dest/color.ini" && -f "$dest/user.css" && -f "$dest/theme.js" ]] || fail "Spicetify theme files missing"
grep -q "spicetify-themes@master/Dribbblish" "$dest/user.css" || fail "Spicetify CSS should import Dribbblish"
grep -q "Dribbblish/theme.js" "$dest/theme.js" || fail "Spicetify JS should load Dribbblish"
grep -q "5aa8b4" "$dest/color.ini" || fail "Spicetify colors should map Stillwater accent"
list="$("$BASH_EXE" "$ROOT/install.sh" --list spicetify)"
printf '%s\n' "$list" | grep -E -q 'Spicetify[[:space:]]+found[[:space:]]+current[[:space:]]+dribbblish' || fail "Spicetify should default to Dribbblish"
out="$("$BASH_EXE" "$ROOT/install.sh" spicetify:base)"
printf '%s\n' "$out" | grep -q 'Installed Spicetify on Base.' || fail "should install Spicetify on Base"
[[ ! -f "$dest/theme.js" ]] || fail "Base should drop Dribbblish's theme.js"
grep -q '@base base' "$dest/user.css" || fail "Base user.css should be installed"
if grep -q 'Dribbblish/user.css' "$dest/user.css"; then fail "Base should not import Dribbblish"; fi
list="$("$BASH_EXE" "$ROOT/install.sh" --list spicetify)"
printf '%s\n' "$list" | grep -E -q 'Spicetify[[:space:]]+found[[:space:]]+current[[:space:]]+base' || fail "installed Base should be current"
"$BASH_EXE" "$ROOT/install.sh" spicetify:dribbblish >/dev/null
[[ -f "$dest/theme.js" ]] || fail "Dribbblish should bring theme.js back"
printf '%s\n' '/* Stillwater Spicetify adapter. Chrome from Dribbblish */' >"$dest/user.css"
list="$("$BASH_EXE" "$ROOT/install.sh" --list spicetify)"
printf '%s\n' "$list" | grep -E -q 'Spicetify[[:space:]]+found[[:space:]]+update[[:space:]]+[^[:space:]]*.*dribbblish' || fail "an unstamped install is the old Dribbblish theme"
"$BASH_EXE" "$ROOT/install.sh" spicetify >/dev/null
grep -q '@base dribbblish' "$dest/user.css" || fail "updating an unstamped install should stamp Dribbblish"
