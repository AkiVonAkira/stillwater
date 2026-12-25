#!/usr/bin/env bash
# Installs every adapter into a home with a space in its path, over configs the user already wrote,
# twice, with and without a terminal. Fails when an install loses the user's settings, writes broken
# JSON, changes something the second time, or replaces a linked dotfile.
# No pipefail: grep -q quits at the first match, and the printf feeding it would count as a failure.
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
NODE="$(type -P node || true)"
BASH_EXE="${BASH:-bash}"
SCRIPT="$(type -P script || true)"
export LC_ALL=C TERM=xterm-256color
unset NO_COLOR

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

# Only the tools the installer needs are on PATH, so an app on this machine is never found or run.
case "$(uname -s)" in
  MINGW* | MSYS* | CYGWIN*) WINDOWS=1; export PATH="/usr/bin:/bin" ;;
  *)
    WINDOWS=0
    mkdir -p "$TMP/bin"
    for tool in awk basename bash cat chmod cksum cmp cp cut date dirname env find getconf grep head ln ls mkdir \
      mktemp mv pgrep printf readlink rm sed sleep sort stty tail tput tr uname wc; do
      if path="$(type -P "$tool")"; then ln -s "$path" "$TMP/bin/$tool"; fi
    done
    export PATH="$TMP/bin"
    ;;
esac
VERSION="$(sed -n 's/^  "version": "\(.*\)",.*/\1/p' "$ROOT/palette.json")"

put() {
  mkdir -p "$(dirname "$H/$1")"
  printf "${@:2}" >"$H/$1"
}

has() {
  grep -qF -- "$2" "$H/$1" || fail "$1 should contain: $2
$(cat "$H/$1")"
}

seed() {
  case "$(uname -s)" in
    Darwin) support="Library/Application Support" spotifast="$support/me.paolino.spotifast" ;;
    Linux) support=".config" spotifast=".config/spotifast" ;;
    *) support="AppData/Roaming" spotifast="AppData/Roaming/paolino/spotifast/config" ;;
  esac
  mkdir -p "$H/.cursor/extensions" "$H/.config/nvim" "$H/.local/share/PrismLauncher" "$H/.local/share/app.harbor" \
    "$H/.t3" "$H/.config/spicetify" "$H/AppData/Local/Microsoft/Windows Terminal"
  # VS Code keeps the extension list on one line.
  put .cursor/extensions/extensions.json '[{"identifier":{"id":"a.first"},"note":"[,]\\""},{"identifier":{"id":"kayzel.stillwater-theme"},"version":"0.1.0"},{"identifier":{"id":"b.last"}}]'
  put .cursor/extensions/.obsolete '{\n  "a.old-1.0.0": true,\n  "kayzel.stillwater-theme-0.1.0": true\n}\n'
  put "$support/Cursor/User/settings.json" '// my { settings\n{\n  /* "workbench.colorTheme": "no" */\n  "editor.fontSize": 13,\n  "[css]": { "workbench.colorTheme": "nested" }, // keep\n}\n'
  put "$support/Code/User/settings.json" '{ "a": "http://x/{y}", "workbench.colorTheme" : "Old", "b": [1, 2] }'
  put "$support/VSCodium/User/settings.json" '{}'
  put "$support/Windsurf/User/settings.json" ''
  put "$support/Code - Insiders/User/settings.json" '{"workbench.colorTheme": "Stillwater"}'
  put "vault one/.obsidian/appearance.json" '{}'
  put "vault two/.obsidian/appearance.json" '{"baseFontSize":16}'
  put .config/obsidian/obsidian.json '{"vaults":{"a":{"path":"%s"},"b":{"path":"%s"},"c":{"path":"%s"}}}' "$H/vault one" "$H/vault two" "$H/gone"
  put "$spotifast/settings.json" '{"volume": 37}'
  put .config/zed/settings.json '{"terminal": {"theme": "mine"}, "theme": "Old", "vim_mode": true}'
  put ".config/sublime-text/Packages/User/Preferences.sublime-settings" '{"color_scheme": "Old", "font_size": 11}'
  put dotfiles/kitty.conf 'font_size 11'
  mkdir -p "$H/.config/kitty"
  ln -s "$H/dotfiles/kitty.conf" "$H/.config/kitty/kitty.conf"
  put dotfiles/btop.conf 'color_theme = "Default"\nvim_keys = true\n'
  mkdir -p "$H/.config/btop"
  chmod 644 "$H/dotfiles/btop.conf"
  ln -s "$H/dotfiles/btop.conf" "$H/.config/btop/btop.conf"
  put .config/ghostty/config 'font-size = 11\ntheme = Old\n'
  put .config/helix/config.toml '[editor]\nmouse = false\n'
  put .config/fastfetch/config.jsonc '{ "mine": 1 }\n'
  put dotfiles/starship.toml 'add_newline = true\n'
  ln -s "$H/dotfiles/starship.toml" "$H/.config/starship.toml"
  put Documents/PowerShell/Microsoft.PowerShell_profile.ps1 'Set-Alias ll ls\n'
  put AppData/Local/Superlogical/Rex/config.ini '[server]\ntailscale_enabled = true\n'
  put .config/Vencord/settings.json '{}'
  put .config/equicord/settings.json '{}'
  put AppData/Roaming/Vencord/settings.json '{}'
  put AppData/Roaming/Equicord/settings.json '{}'
  put .config/ryoku/theme.json '{"mode": "dark", "followWallpaper": true}'
  put .config/fish/user.fish 'set -g mine 1'
}

# Every config that changed has a copy of the original beside it, and no other file has one.
check_copies() {
  local mode="$1" was="$2" out="$3" file
  while IFS= read -r file; do
    if [[ "$file" == *.bak ]]; then
      [[ -f "$was/${file%.bak}" ]] || fail "$mode: $file is a copy of a file the user did not have"
    elif [[ -s "$was/$file" ]] && ! cmp -s "$was/$file" "$H/$file"; then
      cmp -s "$was/$file" "$H/$file.bak" || fail "$mode: $file changed without a copy of the original beside it"
      grep -qF "/${file#./}.bak" <<<"$out" || fail "$mode: the installer should print where the copy of $file is: $out"
    else
      [[ ! -e "$H/$file.bak" ]] || fail "$mode: $file did not change, but has a copy"
    fi
  done < <(cd "$H" && find . -type f)
}

snapshot() {
  # The registered extension carries its install time.
  (cd "$H" && find . -type f | sort | while IFS= read -r file; do
    printf '%s %s\n' "$(sed 's/"installedTimestamp":[0-9]*//' "$file" | cksum)" "$file"
  done)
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
    if [[ "$id" == ryoku && "$(uname -s)" != Linux ]]; then continue; fi
    printf '%s\n' "$out" | grep -E " found +current .* $id +" >/dev/null || fail "$mode: $id is not installed. A new adapter needs its folder and a config in seed(). $out"
  done
  out="$(run "$mode" --all 2>&1)" || fail "$mode: a second --all exited non-zero"
  if grep -q 'Kept your config' <<<"$out"; then fail "$mode: a second install should not copy anything: $out"; fi
  [[ "$(snapshot)" == "$before" ]] || fail "$mode: a second install changed files:
$(printf '%s\n' "$before" >"$TMP/a"; snapshot | grep -vxFf "$TMP/a")"
  [[ ! -e "$T3CODE_HOME" ]] || fail "$mode: an install into STILLWATER_HOME wrote to T3CODE_HOME"
  [[ ! -e "$H/gone" ]] || fail "$mode: Obsidian install created a vault that no longer exists"

  has .cursor/extensions/extensions.json '{"identifier":{"id":"a.first"},"note":"[,]\""},{"identifier":{"id":"b.last"}},{'
  has .cursor/extensions/extensions.json "\"version\":\"$VERSION\""
  has .cursor/extensions/.obsolete '"a.old-1.0.0": true'
  has "$support/Cursor/User/settings.json" '/* "workbench.colorTheme": "no" */'
  has "$support/Cursor/User/settings.json" '"[css]": { "workbench.colorTheme": "nested" }, // keep'
  has "$support/Cursor/User/settings.json" $'\n  "workbench.colorTheme": "Stillwater",'
  [[ "$(cat "$H/$support/Code/User/settings.json")" == '{ "a": "http://x/{y}", "workbench.colorTheme" : "Stillwater", "b": [1, 2] }' ]] || fail "$mode: VS Code settings: $(cat "$H/$support/Code/User/settings.json")"
  [[ "$(cat "$H/.config/zed/settings.json")" == '{"terminal": {"theme": "mine"}, "theme": "Stillwater", "vim_mode": true}' ]] || fail "$mode: Zed settings: $(cat "$H/.config/zed/settings.json")"
  has "vault two/.obsidian/appearance.json" '"baseFontSize":16'
  has "$spotifast/settings.json" '"volume": 37'
  has .config/sublime-text/Packages/User/Preferences.sublime-settings '"font_size": 11'
  has .config/kitty/kitty.conf $'font_size 11'
  grep -qx 'include themes/Stillwater.conf' "$H/.config/kitty/kitty.conf" || fail "$mode: kitty.conf include should be on its own line"
  has .config/btop/btop.conf 'color_theme = "stillwater"'
  has .config/btop/btop.conf 'vim_keys = true'
  if [[ "$WINDOWS" == 0 ]]; then
    [[ -L "$H/.config/btop/btop.conf" && -L "$H/.config/kitty/kitty.conf" ]] || fail "$mode: an install should not replace a linked dotfile"
    [[ "$(ls -l "$H/dotfiles/btop.conf" | cut -c1-10)" == -rw-r--r-- ]] || fail "$mode: an install should keep a config's mode"
  fi
  has .config/ghostty/config 'font-size = 11'
  has .config/helix/config.toml 'mouse = false'
  has .config/fastfetch/config.jsonc.bak '"mine": 1'
  has "$([[ "$WINDOWS" == 1 ]] && echo .config || echo dotfiles)/starship.toml.bak" 'add_newline = true'
  has Documents/PowerShell/Microsoft.PowerShell_profile.ps1.bak 'Set-Alias ll ls'
  has AppData/Local/Superlogical/Rex/config.ini 'tailscale_enabled = true'
  if [[ "$(uname -s)" == Linux ]]; then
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

  # A changed config that already has a copy keeps the first one.
  put "$support/Code/User/settings.json" '{"workbench.colorTheme": "Third"}'
  run "$mode" vscode >/dev/null 2>&1 || fail "$mode: reinstalling over a changed theme exited non-zero"
  has "$support/Code/User/settings.json" '"Stillwater"'
  has "$support/Code/User/settings.json.bak" '"Old"'

  # A config that is not an object is reported, not overwritten.
  for bad in 'oops' 'oops {"a": 1}' '{"a": 1' '{"workbench.colorTheme": }'; do
    put "$support/Code/User/settings.json" '%s' "$bad"
    if out="$(run "$mode" vscode 2>&1)"; then fail "$mode: settings of $bad should fail the install: $out"; fi
    [[ "$(cat "$H/$support/Code/User/settings.json")" == "$bad" ]] || fail "$mode: settings of $bad should stay as they are"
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
  ln -s "$H/repo/vscode" "$H/.cursor/extensions/kayzel.stillwater-theme-$VERSION"
  out="$("$BASH_EXE" "$H/repo/install.sh" cursor 2>&1)" || fail "a linked extension should install: $out"
  [[ -f "$H/repo/vscode/themes/stillwater-color-theme.json" ]] || fail "installing over a link deleted the checkout's theme"
}

# A change that breaks the JSON is undone.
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
    [[ "$(cat "$H/settings.json")" == '{"a": 1}' ]] || fail "a change to $bad should be undone: $(cat "$H/settings.json")"
    grep -q 'put your version back' <<<"$out" || fail "an undone change should say so: $out"
  done
}

# Adapters change a config only through the helpers in install/lib, which keep the copy.
raw="$(grep -nE '(^|[^-])>>? ?"\$|(^|[ ;])(mv|tee) |sed -i|(Write|Append)All|(Set|Add)-Content|Out-File' "$ROOT"/*/install.sh "$ROOT"/*/install.ps1 | grep -vE '>>?"\$tmp"' || true)"
[[ -z "$raw" ]] || fail "use stillwater_write_back, stillwater_write_json or Set-StillwaterConfig, which keep a copy: $raw"

restores
check plain
[[ "$WINDOWS" == 1 ]] || linked
if [[ -n "$SCRIPT" && "$WINDOWS" == 0 ]]; then
  ln -s "$SCRIPT" "$TMP/bin/script"
  check tty
else
  echo "no script command, so the terminal half did not run"
fi
echo "ok"
