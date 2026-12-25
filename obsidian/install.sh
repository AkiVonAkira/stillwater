#!/usr/bin/env bash
set -euo pipefail

ROOT="${STILLWATER_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
# shellcheck source=../install/lib.sh
source "$ROOT/install/lib.sh"
stillwater_init_paths

ACTION="${1:-install}"
shift || true
ID="obsidian"
LABEL="Obsidian"
SRC_DIR="$ROOT/obsidian"

config_jsons() {
  printf '%s\n' \
    "$XDG_CONFIG_HOME/obsidian/obsidian.json" \
    "$STILLWATER_SUPPORT/obsidian/obsidian.json" \
    "$APPDATA/obsidian/obsidian.json"
}

# The vaults Obsidian knows that still exist. The theme goes inside each vault.
vault_paths() {
  local file
  while IFS= read -r file; do
    if [[ -f "$file" ]]; then
      { grep -oE '"path"[[:space:]]*:[[:space:]]*"[^"]+"' "$file" || true; } \
        | sed 's/.*"path"[[:space:]]*:[[:space:]]*"//;s/"$//' \
        | while IFS= read -r vault; do
          if [[ -d "$vault" ]]; then printf '%s\n' "$vault"; fi
        done
    fi
  done < <(config_jsons)
}

theme_dest_for() {
  printf '%s\n' "$1/.obsidian/themes/Stillwater"
}

found() {
  [[ -n "$(vault_paths)" ]]
}

first_dest() {
  local vault
  while IFS= read -r vault; do
    if [[ -n "$vault" ]]; then
      theme_dest_for "$vault"
      return 0
    fi
  done < <(vault_paths)
  printf '%s\n' "$XDG_CONFIG_HOME/obsidian/themes/Stillwater"
}

case "$ACTION" in
  status)
    app="skip"
    if found; then
      app="found"
    fi
    pairs=()
    dests=("$(first_dest)")
    while IFS= read -r vault; do
      [[ -n "$vault" ]] || continue
      dest="$(theme_dest_for "$vault")"
      pairs+=("$SRC_DIR/manifest.json" "$dest/manifest.json" "$SRC_DIR/theme.css" "$dest/theme.css")
      dests+=("$dest")
    done < <(vault_paths)
    theme="none"
    if [[ ${#pairs[@]} -gt 0 ]]; then
      theme="$(stillwater_payload_state "${pairs[@]}")"
    fi
    stillwater_print_copy_status "$ID" "$LABEL" "$app" "$theme" "${dests[@]}"
    ;;
  owns)
    [[ "${1:-}" == "$ID" ]]
    ;;
  install)
    [[ "${1:-}" == "$ID" ]]
    dests=""
    vaults=()
    while IFS= read -r vault; do
      [[ -n "$vault" ]] || continue
      stillwater_check_config "$vault/.obsidian/appearance.json"
      vaults+=("$vault")
    done < <(vault_paths)
    for vault in ${vaults[@]+"${vaults[@]}"}; do
      dest="$(theme_dest_for "$vault")"
      stillwater_copy_file "$SRC_DIR/manifest.json" "$dest/manifest.json"
      stillwater_copy_file "$SRC_DIR/theme.css" "$dest/theme.css"
      stillwater_json_set "$vault/.obsidian/appearance.json" cssTheme '"Stillwater"'
      if [[ -n "$dests" ]]; then
        dests="$dests, $dest"
      else
        dests="$dest"
      fi
    done
    printf '%s\n' "$dests"
    ;;
  *)
    echo "Unknown action: $ACTION" >&2
    exit 1
    ;;
esac
