#!/usr/bin/env bash
set -euo pipefail

ROOT="${STILLWATER_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
# shellcheck source=../install/lib.sh
source "$ROOT/install/lib.sh"
stillwater_init_paths

ACTION="${1:-install}"
shift || true
ID="rex"
LABEL="Rex"
SRC="$ROOT/rex/stillwater.ini"
# Rex for Windows. Rex for Mac imports ghostty/Stillwater under Settings, Themes.
DIR="$LOCALAPPDATA/Superlogical/Rex"

dest_file() {
  printf '%s\n' "$DIR/palettes/stillwater.ini"
}

# Rex reads palettes from the palettes folder next to config.ini, by file name. Its config.ini
# has a global section first, so the two keys go there, never after a [section] line. Without
# use_system_accent_color = false the Windows accent replaces Stillwater's.
set_palette() {
  local conf="$DIR/config.ini"
  local tmp
  if [[ "${STILLWATER_DRY_RUN:-0}" == 1 || ! -f "$conf" ]]; then
    return 0
  fi
  tmp="$(mktemp)" || return 1
  local newline=1
  if [[ -n "$(tail -c 1 "$conf")" ]]; then newline=0; fi
  awk -v BINMODE=3 -v cr="$(stillwater_cr "$conf")" -v newline="$newline" '
    function emit(line) {
      if (seen) printf "%s\n", ending
      ending = sub(/\r$/, "", line) ? "\r" : ""
      printf "%s", line
      seen = 1
    }
    function rest(i) {
      for (i = 1; i <= 2; i++) if (!done[i]) {
        if (global && !newline) ending = cr
        emit(key[i] " = " val[i] cr)
      }
    }
    BEGIN {
      key[1] = "dark_theme_color_palette"; val[1] = "stillwater"
      key[2] = "use_system_accent_color"; val[2] = "false"
      global = 1
    }
    global && /^[[:space:]]*\[/ { rest(); global = 0 }
    global {
      for (i = 1; i <= 2; i++) {
        if ($0 ~ ("^[[:space:]]*" key[i] "[[:space:]]*=")) {
          emit(key[i] " = " val[i] (/\r$/ ? "\r" : ""))
          done[i] = 1
          next
        }
      }
    }
    { emit($0) }
    END { if (global) rest(); if (newline) printf "%s\n", ending }
  ' "$conf" >"$tmp" || { rm -f "$tmp"; return 1; }
  stillwater_write_back "$tmp" "$conf"
}

case "$ACTION" in
  status)
    app="skip"
    if [[ -d "$DIR" ]]; then
      app="found"
    fi
    dest="$(dest_file)"
    stillwater_print_copy_status "$ID" "$LABEL" "$app" "$(stillwater_copy_state "$SRC" "$dest")" "$dest"
    ;;
  owns)
    [[ "${1:-}" == "$ID" ]]
    ;;
  install)
    [[ "${1:-}" == "$ID" ]]
    dest="$(dest_file)"
    stillwater_check_config "$DIR/config.ini"
    stillwater_copy_file "$SRC" "$dest"
    set_palette
    printf '%s\n' "$dest"
    ;;
  *)
    echo "Unknown action: $ACTION" >&2
    exit 1
    ;;
esac
