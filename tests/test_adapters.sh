#!/usr/bin/env bash
# Installs every adapter into a home with a space in its path, over configs the user already wrote,
# twice, with and without a terminal. Fails when an install loses the user's settings, writes broken
# JSON, changes something the second time, replaces a linked dotfile, or mixes line ends.
#
# bash tests/test_adapters.sh [plain|crlf|tty|refuse|refuse-tty|files...]
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
export LC_ALL=C TERM=xterm-256color
unset NO_COLOR
# Git Bash copies the file instead of linking it unless told otherwise. Windows itself makes links only
# in developer mode, but this kind needs no rights and Git Bash treats both alike.
export MSYS=winsymlinks:sys

put() {
  mkdir -p "$(dirname "$H/$1")"
  printf "${@:2}" >"$H/$1"
}

has() {
  # The x keeps the last line end, which $() drops.
  [[ "$(cat "$H/$1" && echo x)" == *"$2"* ]] || fail "$1 should contain: $2
$(cat "$H/$1")"
}

seed() {
  support="$(dirname "$(app_dir Code)")"
  spotifast="$(app_dir spotifast)" zed="$(app_dir zed)" sublime="$(app_dir sublime)" kitty="$(app_dir kitty)"
  btop="$(app_dir btop)" ghostty="$(app_dir ghostty)" helix="$(app_dir helix)" rex="$(app_dir rex)"
  mkdir -p "$H/.cursor/extensions" "$H/.t3"
  for app in nvim prism harbor spicetify windows-terminal; do
    mkdir -p "$H/$(app_dir "$app")"
  done
  # VS Code keeps the extension list on one line.
  put .cursor/extensions/extensions.json '[{"identifier":{"id":"a.first"},"note":"[,]\\""},{"identifier":{"id":"kayzel.stillwater-theme"},"version":"0.1.0"},{"identifier":{"id":"b.last"}}]\n'
  put .cursor/extensions/.obsolete '{\n  "a.old-1.0.0": true,\n  "kayzel.stillwater-theme-0.1.0": true\n}\n'
  put "$support/Cursor/User/settings.json" '// my { settings\n{\n  /* "workbench.colorTheme": "no" */\n  "editor.fontSize": 13,\n  "[css]": { "workbench.colorTheme": "nested" }, // keep\n}\n'
  put "$support/Code/User/settings.json" '{ "a": "http://x/{y}", "workbench.colorTheme" : "Old", "b": [1, 2] }'
  put "$support/VSCodium/User/settings.json" '{}'
  put "$support/Windsurf/User/settings.json" ''
  put "$support/Code - Insiders/User/settings.json" '{"workbench.colorTheme": "Stillwater"}'
  put "vault one/.obsidian/appearance.json" '{}'
  put "vault two/.obsidian/appearance.json" '{"baseFontSize":16}'
  put "$(app_dir obsidian)/obsidian.json" '{"vaults":{"a":{"path":"%s"},"b":{"path":"%s"},"c":{"path":"%s"}}}' "$H/vault one" "$H/vault two" "$H/gone"
  put "$spotifast/settings.json" '{"volume": 37}'
  put "$zed/settings.json" '{"terminal": {"theme": "mine"}, "theme": "Old", "vim_mode": true}'
  put "$sublime/Packages/User/Preferences.sublime-settings" '{"color_scheme": "Old", "font_size": 11}'
  put dotfiles/kitty.conf 'scrollback_lines 5\nfont_size 11'
  mkdir -p "$H/$kitty" "$H/$btop"
  ln -s "$H/dotfiles/kitty.conf" "$H/$kitty/kitty.conf"
  put dotfiles/btop.conf 'color_theme = "Default"\nvim_keys = true\n'
  chmod 644 "$H/dotfiles/btop.conf"
  ln -s "$H/dotfiles/btop.conf" "$H/$btop/btop.conf"
  put "$ghostty/config" 'font-size = 11\ntheme = Old\n'
  put "$helix/config.toml" '[editor]\nmouse = false\n'
  put .config/fastfetch/config.jsonc '{ "mine": 1 }\n'
  put dotfiles/starship.toml 'add_newline = true\n'
  mkdir -p "$H/.config"
  ln -s "$H/dotfiles/starship.toml" "$H/.config/starship.toml"
  put Documents/PowerShell/Microsoft.PowerShell_profile.ps1 'Set-Alias ll ls\n'
  put "$rex/config.ini" '[server]\ntailscale_enabled = true\n'
  put "$(app_dir Vencord)/settings.json" '{}'
  put "$(app_dir equicord)/settings.json" '{}'
  put "$(app_dir noctalia)/config.toml" '[bar]\nenabled = true'
  put .config/ryoku/theme.json '{"mode": "dark", "followWallpaper": true}'
  put .config/fish/user.fish 'set -g other 2\nset -g mine 1'
}

# Every config that changed has a copy of the original beside it, and no other file has one.
check_copies() {
  local mode="$1" was="$2" out="$3" file old
  old=$'\n'"$(sums "$was")"$'\n'
  while IFS= read -r line; do
    file="${line#* * }"
    if [[ "$file" == *.bak ]]; then
      [[ -f "$was/${file%.bak}" ]] || fail "$mode: $file is a copy of a file the user did not have"
    elif [[ -f "$was/$file" && "$old" != *$'\n'"$line"$'\n'* ]]; then
      cmp -s "$was/$file" "$H/$file.bak" || fail "$mode: $file changed without a copy of the original beside it"
      [[ "$out" == *"/${file#./}.bak"* ]] || fail "$mode: the installer should print where the copy of $file is: $out"
    else
      [[ ! -e "$H/$file.bak" ]] || fail "$mode: $file did not change, but has a copy"
    fi
  done < <(sums "$H")
}

# One cksum for every file: Git Bash takes about 40 ms to start a process.
sums() {
  (cd "$1" && find . -type f -exec cksum {} +)
}

snapshot() {
  # The registered extension carries its install time.
  (cd "$H" && {
    find . -type f ! -name extensions.json -exec cksum {} +
    find . -name extensions.json -exec sed 's/"installedTimestamp":[0-9]*//' {} +
  } | sort)
}

# Rewrites every line end in the home. The x keeps the newlines at the end of a file.
line_ends() {
  local from="$1" to="$2" file text
  while IFS= read -r file; do
    text="$(cat "$H/$file" && echo x)"
    text="${text%x}"
    if [[ "$text" == *"$from"* ]]; then printf '%s' "${text//"$from"/$to}" >"$H/$file"; fi
  done < <(cd "$H" && find . -type f)
}

# The adapters that write lines of their own into a config with Windows line ends.
windows_ends() {
  local was="$TMP/crlf/was" file text out before apps=(cursor kitty btop ghostty helix rex)
  if [[ "$OS" == linux ]]; then apps+=(ryoku); fi
  H="$TMP/crlf/my home"
  export STILLWATER_HOME="$H"
  seed
  line_ends $'\n' $'\r\n'
  cp -Rp "$H" "$was"
  out="$(run plain "${apps[@]}" 2>&1)" || fail "crlf: installing exited non-zero: $out"
  check_copies crlf "$was" "$out"
  before="$(snapshot)"
  run plain "${apps[@]}" >/dev/null 2>&1 || fail "crlf: a second install exited non-zero"
  [[ "$(snapshot)" == "$before" ]] || fail "crlf: a second install changed files"
  while IFS= read -r file; do
    case "$file" in
      # Replaced whole, so they are our files now.
      */starship.toml | */config.jsonc | *_profile.ps1) continue ;;
    esac
    [[ -f "$H/$file" && "$(cat "$was/$file")x" == *$'\r\n'* ]] || continue
    text="$(cat "$H/$file" && echo x)"
    [[ "${text//$'\r\n'/}" != *$'\n'* ]] || fail "$file had Windows line ends, and now mixes them: $(printf '%q' "$text")"
  done < <(cd "$was" && find . -type f)

  has "$support/Cursor/User/settings.json" $'\r\n  "workbench.colorTheme": "Stillwater",\r\n'
  has .cursor/extensions/.obsolete $'"a.old-1.0.0": true\r\n'
  has "$kitty/kitty.conf" $'font_size 11\r\ninclude themes/Stillwater.conf'
  has "$btop/btop.conf" $'color_theme = "stillwater"\r\nvim_keys = true\r\n'
  has "$ghostty/config" $'theme = Stillwater\r\n'
  has "$helix/config.toml" $'theme = "stillwater"\r\n[editor]\r\n'
  has "$rex/config.ini" $'use_system_accent_color = false\r\n[server]\r\n'
}

run() {
  if [[ "$1" == tty ]]; then
    # util-linux takes the command after -c, macOS after the file.
    if script --version >/dev/null 2>&1; then
      script -qec "$(printf '%q ' "$BASH_EXE" "$ROOT/install.sh" "${@:2}")" /dev/null </dev/null
    else
      script -q /dev/null "$BASH_EXE" "$ROOT/install.sh" "${@:2}" </dev/null
    fi
  else
    "$BASH_EXE" "$ROOT/install.sh" "${@:2}" </dev/null
  fi
}

check() {
  local mode="$1" out before file
  H="$TMP/$mode/my home"
  export STILLWATER_HOME="$H"
  mkdir -p "$H"
  # A real app folder outside the home must stay untouched.
  export T3CODE_HOME="$TMP/$mode/real t3"

  out="$(run "$mode" --all 2>&1)" || fail "$mode: --all in an empty home exited non-zero: $out"
  [[ -z "$(find "$H" -type f)" ]] || fail "$mode: an install with no apps wrote $(find "$H" -type f)"

  seed
  cp -Rp "$H" "$TMP/$mode/was"
  out="$(run "$mode" --all 2>&1)" || fail "$mode: --all exited non-zero: $out"
  check_copies "$mode" "$TMP/$mode/was" "$out"
  before="$(snapshot)"
  out="$("$BASH_EXE" "$ROOT/install.sh" --list)"
  if printf '%s\n' "$out" | grep -E ' found +(none|update) '; then fail "$mode: rows above should be current after an install"; fi
  # Every folder with an install.sh has to be seeded above.
  for file in "$ROOT"/*/install.sh; do
    id="$(basename "$(dirname "$file")")"
    if [[ "$id" == vscode ]]; then id=cursor; fi
    if [[ ( "$id" == ryoku || "$id" == noctalia ) && "$OS" != linux ]]; then continue; fi
    printf '%s\n' "$out" | grep -E " found +current .* $id +" >/dev/null || fail "$mode: $id is not installed. A new adapter needs its folder and a config in seed(). $out"
  done
  out="$(run "$mode" --all 2>&1)" || fail "$mode: a second --all exited non-zero"
  if grep -q 'Kept your config' <<<"$out"; then fail "$mode: a second install should not copy anything: $out"; fi
  [[ "$(snapshot)" == "$before" ]] || fail "$mode: a second install changed files:
$(printf '%s\n' "$before" >"$TMP/a"; snapshot | grep -vxFf "$TMP/a")"
  [[ ! -e "$T3CODE_HOME" ]] || fail "$mode: an install into STILLWATER_HOME wrote to T3CODE_HOME"
  [[ ! -e "$H/gone" ]] || fail "$mode: Obsidian install created a vault that no longer exists"

  has .cursor/extensions/extensions.json '{"identifier":{"id":"a.first"},"note":"[,]\""},{"identifier":{"id":"b.last"}},{'
  has .cursor/extensions/extensions.json "\"version\":\"$version\""
  has .cursor/extensions/.obsolete '"a.old-1.0.0": true'
  has "$support/Cursor/User/settings.json" '/* "workbench.colorTheme": "no" */'
  has "$support/Cursor/User/settings.json" '"[css]": { "workbench.colorTheme": "nested" }, // keep'
  has "$support/Cursor/User/settings.json" $'\n  "workbench.colorTheme": "Stillwater",'
  [[ "$(cat "$H/$support/Code/User/settings.json")" == '{ "a": "http://x/{y}", "workbench.colorTheme" : "Stillwater", "b": [1, 2] }' ]] || fail "$mode: VS Code settings: $(cat "$H/$support/Code/User/settings.json")"
  [[ "$(cat "$H/$zed/settings.json")" == '{"terminal": {"theme": "mine"}, "theme": "Stillwater", "vim_mode": true}' ]] || fail "$mode: Zed settings: $(cat "$H/$zed/settings.json")"
  has "vault two/.obsidian/appearance.json" '"baseFontSize":16'
  has "$spotifast/settings.json" '"volume": 37'
  has "$sublime/Packages/User/Preferences.sublime-settings" '"font_size": 11'
  has "$kitty/kitty.conf" $'font_size 11'
  grep -qx 'include themes/Stillwater.conf' "$H/$kitty/kitty.conf" || fail "$mode: kitty.conf include should be on its own line"
  has "$btop/btop.conf" 'color_theme = "stillwater"'
  has "$btop/btop.conf" 'vim_keys = true'
  [[ -L "$H/$btop/btop.conf" && -L "$H/$kitty/kitty.conf" && -L "$H/.config/starship.toml" ]] || fail "$mode: an install should not replace a linked dotfile"
  if [[ "$OS" != windows ]]; then
    [[ "$(ls -l "$H/dotfiles/btop.conf" | cut -c1-10)" == -rw-r--r-- ]] || fail "$mode: an install should keep a config's mode"
  fi
  has "$ghostty/config" 'font-size = 11'
  has "$helix/config.toml" 'mouse = false'
  has .config/fastfetch/config.jsonc.bak '"mine": 1'
  has dotfiles/starship.toml.bak 'add_newline = true'
  has Documents/PowerShell/Microsoft.PowerShell_profile.ps1.bak 'Set-Alias ll ls'
  has "$rex/config.ini" 'tailscale_enabled = true'
  if [[ "$OS" == linux ]]; then
    grep -qx 'set -g mine 1' "$H/.config/fish/user.fish" || fail "$mode: user.fish should keep the user's last line"
    has .config/ryoku/theme.json '"followWallpaper": false'
  fi
  if [[ -n "$NODE" ]]; then
    for file in .cursor/extensions/extensions.json .cursor/extensions/.obsolete "$support/Code/User/settings.json" \
      "$support/VSCodium/User/settings.json" "$support/Windsurf/User/settings.json" .config/ryoku/theme.json \
      "vault one/.obsidian/appearance.json" "vault two/.obsidian/appearance.json" "$spotifast/settings.json"; do
      "$NODE" -e 'JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"))' "$H/$file" 2>/dev/null || fail "$mode: $file is not valid JSON: $(cat "$H/$file")"
    done
  fi

}

refuse() {
  local mode="$1" out bad settings
  H="$TMP/refuse-$mode/my home"
  settings="$(app_dir Code)/User/settings.json"
  export STILLWATER_HOME="$H"
  put "$settings" '{"workbench.colorTheme": "Old"}'
  put .cursor/extensions/extensions.json '[]'
  run "$mode" vscode cursor >/dev/null 2>&1 || fail "$mode: installing VS Code and Cursor exited non-zero"

  # A changed config that already has a copy keeps the first one.
  put "$settings" '{"workbench.colorTheme": "Third"}'
  run "$mode" vscode >/dev/null 2>&1 || fail "$mode: reinstalling over a changed theme exited non-zero"
  has "$settings" '"Stillwater"'
  has "$settings.bak" '"Old"'
  has "$settings.bak.1" '"Third"'

  # A config that is not an object is reported, not overwritten.
  for bad in 'oops' 'oops {"a": 1}' '{"a": 1' '{"workbench.colorTheme": }'; do
    put "$settings" '%s' "$bad"
    if out="$(run "$mode" vscode 2>&1)"; then fail "$mode: settings of $bad should fail the install: $out"; fi
    [[ "$(cat "$H/$settings")" == "$bad" ]] || fail "$mode: settings of $bad should stay as they are"
  done
  put .cursor/extensions/extensions.json '{"foo": "bar", "arr": [1, 2]}'
  if out="$(run "$mode" cursor 2>&1)"; then fail "$mode: an extensions.json that is not a list should fail: $out"; fi
  has .cursor/extensions/extensions.json '{"foo": "bar", "arr": [1, 2]}'
}

# A theme folder linked to this checkout installs over itself without deleting it.
linked() {
  H="$TMP/linked"
  export STILLWATER_HOME="$H"
  mkdir -p "$H/repo" "$H/.cursor/extensions"
  cp -R "$ROOT/vscode" "$ROOT/install" "$ROOT/install.sh" "$ROOT/palette.json" "$H/repo/"
  ln -s "$H/repo/vscode" "$H/.cursor/extensions/kayzel.stillwater-theme-$version"
  out="$("$BASH_EXE" "$H/repo/install.sh" cursor 2>&1)" || fail "a linked extension should install: $out"
  [[ -f "$H/repo/vscode/themes/stillwater-color-theme.json" ]] || fail "installing over a link deleted the checkout's theme"
}

# Invalid changes must never reach the live file.
restores() {
  local bad
  H="$TMP/restore"
  for bad in '{"a": 1' '{"a": 1,}'; do
    rm -rf "$H"
    put settings.json '{"a": 1}'
    printf '%s' "$bad" >"$H/tmp"
    if out="$("$BASH_EXE" -c 'source "$1/install/lib.sh"; stillwater_write_json "$2/tmp" "$2/settings.json"' _ "$ROOT" "$H" 2>&1)"; then
      fail "a change to $bad should fail"
    fi
    [[ "$(cat "$H/settings.json")" == '{"a": 1}' ]] || fail "a change to $bad should be rejected: $(cat "$H/settings.json")"
    grep -q 'left it alone' <<<"$out" || fail "a rejected change should say so: $out"
  done
}

mixed_ends() {
  H="$TMP/mixed"
  put config 'a = 1\r\nb = 2\ntheme = Old\r\ntheme2 = x\n'
  stillwater_set_line "$H/config" theme 'theme = New' 2>/dev/null
  printf 'a = 1\r\nb = 2\ntheme = New\r\ntheme2 = x\n' | cmp -s - "$H/config" || fail "a changed line should keep its own end, and the others theirs: $(od -c "$H/config")"
}

# Adapters change a config only through the helpers in install/lib, which keep the copy.
raw="$(grep -nE '(^|[^-])>>? ?"\$|(^|[ ;])(mv|tee) |sed -i|(Write|Append)All|(Set|Add)-Content|Out-File' "$ROOT"/*/install.sh "$ROOT"/*/install.ps1 | grep -vE '>>?"\$tmp"' || true)"
[[ -z "$raw" ]] || fail "use stillwater_write_back, stillwater_write_json or Set-StillwaterConfig, which keep a copy: $raw"

if [[ $# -eq 0 ]]; then set -- plain crlf tty refuse refuse-tty files; fi
for mode in "$@"; do
  case "$mode" in
    plain) check plain ;;
    crlf) windows_ends ;;
    refuse) refuse plain ;;
    tty | refuse-tty)
      if ! type -P script >/dev/null; then
        echo "no script command, so $mode did not run"
      elif [[ "$mode" == tty ]]; then
        check tty
      else
        refuse tty
      fi
      ;;
    files)
      restores
      linked
      mixed_ends
      ;;
    *) fail "no part named $mode" ;;
  esac
done
echo "ok"
