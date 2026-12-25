#!/usr/bin/env bash
# The picker's rows, bases and layout, and the version stamps status reads.
# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

stillwater_picker_parse $'cursor|Cursor|found|none||/tmp/cursor\nvscode|Visual Studio Code|skip|none||\nhelix|Helix|found|current||\nzed|Zed|found|update|modified|/tmp/zed'
[[ "${SW_SELECTED[0]}" == 1 ]] || fail "install target should be preselected"
[[ "${SW_SELECTED[1]}" == 0 ]] || fail "missing app should stay off"
[[ "${SW_SELECTED[2]}" == 0 ]] || fail "up to date app should stay off"
[[ "${SW_SELECTED[3]}" == 1 ]] || fail "update target should be preselected"
[[ "${SW_DESTS[0]}" == /tmp/cursor ]] || fail "picker should keep dest paths"
if grep -E -q 'param\([^)]*\$home([, )])' "$ROOT/install.ps1"; then
  fail "nested install job must not bind \$home; HOME is read-only in a nested runspace"
fi
stillwater_picker_selectable found || fail "found should be selectable"
if stillwater_picker_selectable skip; then fail "skip should not be selectable"; fi
stillwater_picker_init_style
# Rows arrive while the picker is open: a re-sort keeps the user's toggles and
# the app under the cursor.
SW_IDS=()
stillwater_picker_merge $'zed|Zed|found|update||/tmp/zed'
SW_MOVED=0
SW_SELECTED[0]=0
stillwater_picker_merge $'cursor|Cursor|found|none||/tmp/c\nzed|Zed|found|update||/tmp/zed'
[[ "${SW_IDS[0]}" == cursor && "$SW_CURSOR" == 0 ]] || fail "before the user moves, the cursor should sit on the first app"
[[ "${SW_SELECTED[1]}" == 0 && "${SW_SELECTED[0]}" == 1 ]] || fail "a re-sort should keep a toggled-off row off and preselect the new one"
SW_CURSOR=1
SW_MOVED=1
stillwater_picker_merge $'btop|btop|found|none||/tmp/b\ncursor|Cursor|found|none||/tmp/c\nzed|Zed|found|update||/tmp/zed'
[[ "${SW_IDS[$SW_CURSOR]}" == zed ]] || fail "after the user moves, the cursor should stay on its app"
bar="$(stillwater_progress_bar 1 2 4 1)"
[[ "$bar" == $'██▒░' ]] || fail "progress bar should fill completed cells and mark the busy cell"
SW_COLS=40
SW_FOOTER_LINES=2
[[ "$(stillwater_keymap_select | wc -l)" -eq 2 ]] || fail "narrow terminals should wrap the keymap"
SW_COLS=120
SW_FOOTER_LINES=1
[[ "$(stillwater_keymap_select | wc -l)" -eq 1 ]] || fail "wide terminals should keep the keymap on one line"
unset SW_COLS SW_FOOTER_LINES
stillwater_picker_parse $'vencord|Vencord|found|current||/tmp/v|base=Base,midnight=Midnight,comfy=Comfy (Outdated)|midnight\nspicetify|Spicetify|skip|none||/tmp/s|base=Base,dribbblish=Dribbblish|dribbblish\ncursor|Cursor|found|none||/tmp/c'
[[ "$SW_HAS_BASES" == 1 ]] || fail "picker should notice base themes"
[[ "${SW_B_COUNT[0]}" == 3 && "${SW_B_SEL[0]}" == 1 ]] || fail "picker should start on the installed base"
[[ "${SW_B_COUNT[2]}" == 0 ]] || fail "apps without bases should have none"
[[ "${SW_SELECTED[0]}" == 0 ]] || fail "up to date row with bases should start off"
stillwater_picker_cycle_base 0 1 || fail "right should move the base"
[[ "$(stillwater_picker_base_key 0)" == comfy ]] || fail "right from Midnight is Comfy"
[[ "${SW_SELECTED[0]}" == 1 ]] || fail "changing the base should select the row"
stillwater_picker_theme_into t 0
[[ "$t" == switch ]] || fail "a new base on an installed app is a switch"
SW_STRIP_MODE=full
SW_W_STRIP=0
SW_ACCENT="<accent>" SW_ACCENT_DEEP="<deep>" SW_MUTED="<muted>" stillwater_picker_strip_into strip 0 1
[[ "$strip" == *"<deep>Midnight"* ]] || fail "on a switch the installed base should keep the Up to date color"
[[ "$strip" == *"<accent>Comfy (Outdated)"* ]] || fail "on a switch the chosen base should be the accent"
stillwater_picker_cycle_base 0 1
[[ "$(stillwater_picker_base_key 0)" == base ]] || fail "right from the last base wraps to the first"
stillwater_picker_cycle_base 0 1
[[ "${SW_SELECTED[0]}" == 0 ]] || fail "back on the installed base should restore the row's default"
if stillwater_picker_cycle_base 2 1; then fail "apps without bases should not cycle"; fi
SW_CURSOR=0
COLUMNS=200 LINES=40 stillwater_picker_layout
[[ "$SW_STRIP_MODE" == full ]] || fail "wide terminals should show every base"
stillwater_picker_strip_into strip 0 1
plain="$(printf '%s' "$strip" | sed 's/\x1b\[[0-9;]*m//g')"
[[ "$plain" == "[ Base / Midnight / Comfy (Outdated) ]" ]] || fail "base strip should list every base: $plain"
stillwater_picker_keymap_text="$(stillwater_keymap_select)"
printf '%s' "$stillwater_picker_keymap_text" | grep -q 'base' || fail "keymap should name the base keys when an app has bases"
COLUMNS=60 LINES=40 stillwater_picker_layout
[[ "$SW_STRIP_MODE" == tag ]] || fail "narrow terminals should show only the chosen base"
for cols in 30 60 90 200; do
  COLUMNS=$cols LINES=12 stillwater_picker_layout
  for i in 0 1 2; do
    stillwater_picker_row_into row "$i"
    plain="$(printf '%s' "$row" | sed 's/\x1b\[[0-9;]*m//g')"
    [[ ${#plain} -lt "$cols" ]] || fail "picker rows must not reach the last column at $cols cols"
  done
done
COLUMNS=80 LINES=8 stillwater_picker_layout
[[ $((SW_HEAD_LINES + SW_LIST_H + SW_FOOTER_LINES)) -le 8 ]] || fail "picker frame must fit the terminal height"
unset COLUMNS LINES
[[ "$(stillwater_display_path "$HOME/foo/bar")" == "~/foo/bar" ]] || fail "display path should use ~"
[[ "$(stillwater_display_path "$HOME/.t3/userdata/themes/stillwater.json")" == "~/.t3/userdata/themes" ]] || fail "display path should drop the file name"
[[ "$(stillwater_display_path "$HOME/.cursor/extensions/kayzel.stillwater-theme-$version")" == "~/.cursor/extensions" ]] || fail "display path should drop the extension folder name"
# Status reads an installed copy's stamp to tell an old version from a modified
# file. One file per stamp format; npm run version:check covers every file.
for file in vscode/package.json zed/extension.toml vencord/midnight/Stillwater.theme.css spicetify/color.ini kitty/Stillwater.conf; do
  [[ "$(stillwater_peek_version "$ROOT/$file")" == "$version" ]] || fail "status should read the version stamp in $file"
done
for base in base midnight system24 oldcord surcord; do
  [[ "$(stillwater_peek_base "$ROOT/vencord/$base/Stillwater.theme.css")" == "$base" ]] || fail "vencord $base file should stamp its base"
done
[[ "$(stillwater_base_label "base=Base,comfy=Comfy (Outdated)" comfy)" == "Comfy (Outdated)" ]] || fail "base label lookup"
stillwater_base_valid "base=Base,comfy=Comfy (Outdated)" comfy || fail "comfy is a valid base"
if stillwater_base_valid "base=Base" comfy; then fail "comfy is not in that spec"; fi
[[ "$(stillwater_peek_base "$ROOT/spicetify/dribbblish/user.css")" == dribbblish ]] || fail "spicetify dribbblish should stamp its base"
[[ "$(stillwater_peek_base "$ROOT/spicetify/base/user.css")" == base ]] || fail "spicetify base should stamp its base"
[[ -z "$(stillwater_peek_version "$ROOT/t3/stillwater.json")" ]] || fail "t3 schema version is not a theme stamp"
[[ -z "$(stillwater_status_note current "$version")" ]] || fail "current rows should omit the shared version"
[[ "$(stillwater_status_note update 0.0.1)" == "0.0.1 to $version" ]] || fail "behind apps should show old version to new version"
[[ "$(stillwater_status_note update "$version")" == Modified ]] || fail "same stamp with file drift is Modified"
[[ "$(stillwater_status_note update "")" == Modified ]] || fail "no dest stamp with file drift is Modified"
