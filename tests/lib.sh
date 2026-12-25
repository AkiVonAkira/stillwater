# No pipefail: grep -q quits at the first match, and the printf feeding it would count as a failure.
set -eu

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
BASH_EXE="${BASH:-bash}"
NODE="$(type -P node || true)"

export STILLWATER_HOME="$TMP"

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

# Row widths count characters, so the checks need a UTF-8 locale.
if [[ "$(printf '…' | wc -m | tr -d ' ')" != 1 ]]; then
  utf8="$(locale -a 2>/dev/null | grep -iE '^(C|en_US)\.utf-?8$' | head -n 1 || true)"
  export LC_ALL="${utf8:-C.UTF-8}"
fi

# Only the tools the installer needs are on PATH, so an app on this machine is never found or run.
# Git Bash tools do not start from another folder, and its /usr/bin holds no themed apps.
case "$(uname -s)" in
  MINGW* | MSYS* | CYGWIN*) export PATH="/usr/bin:/bin" ;;
  *)
    mkdir -p "$TMP/bin"
    for tool in awk basename bash cat chmod cksum cmp cp cut date dirname env find getconf grep head kill ln ls mkdir \
      mktemp mv pgrep printf readlink rm script sed seq sleep sort stty tail tput tr uname wc; do
      if path="$(type -P "$tool")"; then ln -s "$path" "$TMP/bin/$tool"; fi
    done
    export PATH="$TMP/bin"
    ;;
esac

export STILLWATER_ROOT="$ROOT"
# shellcheck source=../install/lib.sh
source "$ROOT/install/lib.sh"
# shellcheck source=../install/picker.sh
source "$ROOT/install/picker.sh"
stillwater_init_paths
# The layout checks set COLUMNS and LINES. The size of the terminal running the tests must not win.
stillwater_tty_size() { :; }
version="$(stillwater_version)"
version_re="${version//./\\.}"
OS="$(stillwater_platform)"

app_dir() {
  local support=".config" config=".config" data=".local/share"
  case "$OS" in
    windows) support="AppData/Roaming" config="$support" data="$support" ;;
    darwin) support="Library/Application Support" data="$support" ;;
  esac
  case "$OS:$1" in
    windows:spotifast) echo "$support/paolino/spotifast/config" ;;
    darwin:spotifast) echo "$support/me.paolino.spotifast" ;;
    windows:nvim) echo "AppData/Local/nvim" ;;
    windows:zed) echo "$config/Zed" ;;
    linux:sublime) echo "$support/sublime-text" ;;
    *:sublime) echo "$support/Sublime Text" ;;
    darwin:ghostty) echo "$support/com.mitchellh.ghostty" ;;
    *:harbor) echo "$data/app.harbor" ;;
    *:prism) echo "$data/PrismLauncher" ;;
    *:rex) echo "AppData/Local/Superlogical/Rex" ;;
    *:windows-terminal) echo "AppData/Local/Microsoft/Windows Terminal" ;;
    *:nvim | *:zed | *:btop | *:helix | *:kitty | *:ghostty | *:spicetify) echo "$config/$1" ;;
    *) echo "$support/$1" ;;
  esac
}
