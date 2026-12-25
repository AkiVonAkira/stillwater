#!/usr/bin/env bash
set -euo pipefail

ROOT="${STILLWATER_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
# shellcheck source=../install/lib.sh
source "$ROOT/install/lib.sh"
stillwater_init_paths

ACTION="${1:-install}"
shift || true
ID="starship"
LABEL="Starship"
THEME_SRC="$ROOT/starship/starship.toml"
PROFILE_SRC="$ROOT/starship/Microsoft.PowerShell_profile.ps1"

theme_dest() {
  printf '%s\n' "$XDG_CONFIG_HOME/starship.toml"
}

profile_dest() {
  printf '%s\n' "$(stillwater_documents)/PowerShell/Microsoft.PowerShell_profile.ps1"
}

found() {
  # The install replaces the PowerShell profile, so PowerShell alone, which every Windows has, is not enough.
  local profile
  profile="$(profile_dest)"
  # The profile path is the one PowerShell 7 reads on Windows. A pwsh on Linux keeps its profile elsewhere.
  if [[ "$(stillwater_platform)" != windows && ! -d "${profile%/*}" ]]; then
    return 1
  fi
  stillwater_has_cmd starship || [[ -f "$(theme_dest)" ]] || grep -qs 'starship init' "$profile"
}

case "$ACTION" in
  status)
    app="skip"
    if found; then
      app="found"
    fi
    theme="$(theme_dest)"
    profile="$(profile_dest)"
    stillwater_print_copy_status "$ID" "$LABEL" "$app" \
      "$(stillwater_payload_state "$THEME_SRC" "$theme" "$PROFILE_SRC" "$profile")" \
      "$theme" "$profile"
    ;;
  owns)
    [[ "${1:-}" == "$ID" ]]
    ;;
  install)
    [[ "${1:-}" == "$ID" ]]
    theme="$(theme_dest)"
    profile="$(profile_dest)"
    stillwater_check_config "$theme" "$profile"
    stillwater_replace_config "$THEME_SRC" "$theme"
    stillwater_replace_config "$PROFILE_SRC" "$profile"
    printf '%s\n' "$theme"
    ;;
  *)
    echo "Unknown action: $ACTION" >&2
    exit 1
    ;;
esac
