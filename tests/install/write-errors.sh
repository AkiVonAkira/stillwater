#!/usr/bin/env bash
source "$(dirname "$0")/../lib.sh"

short_write() (
  export TMPDIR="$TMP/staging"
  mkdir -p "$TMPDIR"
  printf 'keep this' >"$TMP/config"
  printf 'new data' >"$TMP/source"
  cat() {
    if [[ "$1" == "$TMP/source" ]]; then printf 'cut'; return 1; fi
    command cat "$@"
  }
  if stillwater_replace_config "$TMP/source" "$TMP/config"; then fail "accepted a short temp write"; fi
  [[ "$(cat "$TMP/config")" == 'keep this' && -z "$(ls -A "$TMPDIR")" ]] || fail "failed write changed config or left temp files"
)

no_links() (
  printf 'mine' >"$TMP/nolinks"
  ln() { return 1; }
  stillwater_backup "$TMP/nolinks" || fail "backup requires hard links"
  cmp -s "$TMP/nolinks" "$TMP/nolinks.bak" || fail "bad backup without hard links"
  printf 'later' >"$TMP/nolinks"
  ln() { printf 'other install' >"$2"; return 1; }
  if stillwater_backup "$TMP/nolinks"; then fail "accepted a backup collision"; fi
  [[ "$(cat "$TMP/nolinks.bak.1")" == 'other install' ]] || fail "overwrote a concurrent backup"
)

helix_bom() (
  printf '\357\273\277[editor]\r\nmouse = true' >"$TMP/helix"
  stillwater_set_line "$TMP/helix" theme 'theme = "stillwater"' add
  stillwater_set_line "$TMP/helix" theme 'theme = "stillwater"' add
  printf '\357\273\277theme = "stillwater"\r\n[editor]\r\nmouse = true' | cmp -s - "$TMP/helix" || fail "Helix moved the BOM"
)

registry_bom() (
  mkdir -p "$TMP/ext"
  printf '\357\273\277[]' >"$TMP/ext/extensions.json"
  stillwater_register_vscode_extension "$TMP/ext/stillwater" || fail "refused registry BOM"
  printf '\357\273\277[' | cmp -s - <(head -c 4 "$TMP/ext/extensions.json") || fail "lost registry BOM"
)

rex_end() (
  rex="$TMP/$(app_dir rex)"
  mkdir -p "$rex"
  printf 'a = 1\r\nb = 2' >"$rex/config.ini"
  "$BASH_EXE" "$ROOT/rex/install.sh" install rex >/dev/null
  printf 'a = 1\r\nb = 2\r\ndark_theme_color_palette = stillwater\r\nuse_system_accent_color = false' |
    cmp -s - "$rex/config.ini" || fail "Rex mixed line endings"
)

for check in short_write no_links helix_bom registry_bom rex_end; do
  "$check"
done
