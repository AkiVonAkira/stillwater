#!/usr/bin/env bash
set -euo pipefail

ROOT="${STILLWATER_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
# shellcheck source=../install/lib.sh
source "$ROOT/install/lib.sh"
stillwater_init_paths

ID=noctalia
SRC="$ROOT/noctalia/Stillwater.json"
DEST="$XDG_CONFIG_HOME/noctalia/palettes/Stillwater.json"

case "${1:-install}" in
  status)
    app=skip
    if [[ "$(stillwater_platform)" != linux ]]; then
      app=n/a
    elif stillwater_has_cmd noctalia || [[ -d "$XDG_CONFIG_HOME/noctalia" ]]; then
      app=found
    fi
    stillwater_print_copy_status "$ID" Noctalia "$app" "$(stillwater_payload_state "$SRC" "$DEST")" "$DEST"
    ;;
  owns)
    [[ "${2:-}" == "$ID" ]]
    ;;
  install)
    [[ "${2:-}" == "$ID" ]]
    stillwater_replace_config "$SRC" "$DEST"
    if [[ -z "${STILLWATER_HOME:-}" && "${STILLWATER_DRY_RUN:-0}" != 1 ]] && noctalia msg color-scheme-get >/dev/null 2>&1; then
      noctalia msg color-scheme-set custom Stillwater
    fi
    printf '%s\n' "$DEST"
    ;;
  *)
    exit 1
    ;;
esac
