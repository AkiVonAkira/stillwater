#!/usr/bin/env bash
# Kitty, Ryoku and Ghostty.
# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

kitty="$TMP/$(app_dir kitty)"
ghostty="$TMP/$(app_dir ghostty)"
rm -rf "$kitty"
mkdir -p "$kitty"
printf '%s\n' 'background #000000' >"$kitty/current-theme.conf"
printf '%s\n' 'include current-theme.conf' >"$kitty/kitty.conf"
list="$("$BASH_EXE" "$ROOT/install.sh" --list kitty)"
printf '%s\n' "$list" | grep -E -q 'Kitty[[:space:]]+found[[:space:]]+none' || fail "foreign current-theme.conf is not a Stillwater dest"
printf '%s\n' 'font_size 11' >"$kitty/kitty.conf"
rm -f "$kitty/current-theme.conf"
rm -f "$kitty/themes/Stillwater.conf"
out="$("$BASH_EXE" "$ROOT/install.sh" kitty)"
printf '%s\n' "$out" | grep -q 'Installed Kitty.' || fail "should install Kitty"
[[ -f "$kitty/themes/Stillwater.conf" ]] || fail "Kitty theme missing"
grep -q 'themes/Stillwater.conf' "$kitty/kitty.conf" || fail "Kitty config should include Stillwater"
grep -q "#5aa8b4" "$kitty/themes/Stillwater.conf" || fail "Kitty theme should map Stillwater accent"

# Ryoku re-renders current-theme.conf, so Stillwater goes in user.conf.
printf '%s\n' 'include current-theme.conf' 'globinclude user.conf' >"$kitty/kitty.conf"
printf '%s\n' 'background #000000' >"$kitty/current-theme.conf"
"$BASH_EXE" "$ROOT/install.sh" kitty >/dev/null
"$BASH_EXE" "$ROOT/install.sh" kitty >/dev/null
[[ "$(grep -c 'themes/Stillwater.conf' "$kitty/user.conf")" == 1 ]] || fail "Ryoku kitty should include Stillwater once in user.conf"
grep -q '#000000' "$kitty/current-theme.conf" || fail "Ryoku kitty should leave current-theme.conf to matugen"
if [[ "$(stillwater_platform)" == linux ]]; then
  mkdir -p "$TMP/.config/fish" "$TMP/.local/share/ryoku"
  printf '%s\n' 'set -g foo bar' >"$TMP/.config/fish/user.fish"
  ryoku_bin="$TMP/ryoku-bin"
  mkdir -p "$ryoku_bin"
  for cmd in ryogami ryoku-shell; do
    printf '#!/usr/bin/env bash\nprintf "%%s %%s\\n" "%s" "$*" >>"%s/ryoku-calls"\n' "$cmd" "$TMP" >"$ryoku_bin/$cmd"
    chmod +x "$ryoku_bin/$cmd"
  done
  PATH="$ryoku_bin:$PATH" "$BASH_EXE" "$ROOT/install.sh" ryoku >/dev/null
  PATH="$ryoku_bin:$PATH" "$BASH_EXE" "$ROOT/install.sh" ryoku >/dev/null
  grep -qx 'ryogami settings set theme.policy fixed' "$TMP/ryoku-calls" || fail "Ryoku should set the fixed colour policy"
  grep -qx 'ryogami settings set theme.staticTheme stillwater' "$TMP/ryoku-calls" || fail "Ryoku should pick Stillwater as the fixed scheme"
  grep -q 'fish_color_command 5aa8b4' "$TMP/.config/fish/stillwater.fish" || fail "Ryoku fish palette missing"
  [[ "$(grep -c 'stillwater.fish' "$TMP/.config/fish/user.fish")" == 1 ]] || fail "user.fish should source Stillwater once"
  grep -q 'set -g foo bar' "$TMP/.config/fish/user.fish" || fail "user.fish should keep the user's lines"
fi

mkdir -p "$ghostty"
printf '%s\n' 'theme = something' >"$ghostty/config"
out="$("$BASH_EXE" "$ROOT/install.sh" ghostty)"
printf '%s\n' "$out" | grep -q 'Installed Ghostty.' || fail "should install Ghostty"
[[ -f "$ghostty/themes/Stillwater" ]] || fail "Ghostty theme missing"
grep -q '^theme = Stillwater$' "$ghostty/config" || fail "Ghostty config should set Stillwater"
grep -q "#5aa8b4" "$ghostty/themes/Stillwater" || fail "Ghostty theme should map Stillwater accent"
printf '%s\n' 'config-file = ryoku-colors' >"$ghostty/config"
"$BASH_EXE" "$ROOT/install.sh" ghostty >/dev/null
grep -q '^config-file = ryoku-colors$' "$ghostty/config" || fail "Ghostty should keep config-file includes"
if grep -q '^theme =' "$ghostty/config"; then fail "Ghostty should not add theme = when absent"; fi
printf '%s\n' 'config-file = ryoku-colors' 'config-file = ?user.conf' >"$ghostty/config"
printf '%s' 'keybind = ctrl+v=paste_from_clipboard' >"$ghostty/user.conf"
"$BASH_EXE" "$ROOT/install.sh" ghostty >/dev/null
"$BASH_EXE" "$ROOT/install.sh" ghostty >/dev/null
[[ "$(grep -c '^config-file = themes/Stillwater$' "$ghostty/user.conf")" == 1 ]] || fail "Ryoku ghostty should load Stillwater once from user.conf"
grep -qx 'keybind = ctrl+v=paste_from_clipboard' "$ghostty/user.conf" || fail "Ryoku ghostty should keep the user's lines"
if grep -q 'Stillwater' "$ghostty/config"; then fail "Ryoku ghostty should leave config to Ryoku"; fi
