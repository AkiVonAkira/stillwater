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

mkdir -p "$TMP/bin"
export PATH="$TMP/bin:$PATH"
printf 'current_theme = stillwater\ninject_css = 0\n' >"$spicetify/config-xpui.ini"
cat >"$TMP/bin/spicetify" <<'STUB'
#!/usr/bin/env bash
if [[ "$1" == -c ]]; then echo "$STILLWATER_CONFIG"; fi
if [[ "$2" == inject_css ]]; then printf 'current_theme = stillwater\ncolor_scheme = stillwater\ninject_css = 1\nreplace_colors = 1\noverwrite_assets = 1\ninject_theme_js = 1\n' >"$STILLWATER_CONFIG"; fi
STUB
chmod +x "$TMP/bin/spicetify"
export STILLWATER_CONFIG="$spicetify/config-xpui.ini"
"$BASH_EXE" "$ROOT/install.sh" spicetify >/dev/null
grep -qx 'inject_css = 0' "$STILLWATER_CONFIG.bak" || fail "Spicetify lost the previous CSS setting"
grep -qx 'inject_css = 1' "$STILLWATER_CONFIG" || fail "Spicetify did not apply the CSS setting"
"$BASH_EXE" "$ROOT/install.sh" spicetify >/dev/null
[[ ! -e "$STILLWATER_CONFIG.bak.1" ]] || fail "unchanged Spicetify install made another backup"
