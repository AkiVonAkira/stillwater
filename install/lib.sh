# Shared helpers for Stillwater install scripts. Sourced by install.sh and */install.sh.

: "${STILLWATER_ROOT:=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export STILLWATER_ROOT

stillwater_platform() {
  case "${OSTYPE:-}" in
    darwin*) echo darwin ;;
    msys* | cygwin* | mingw*) echo windows ;;
    *) echo linux ;;
  esac
}

stillwater_os_label() {
  if [[ -n "${STILLWATER_OS_LABEL:-}" ]]; then
    printf '%s' "$STILLWATER_OS_LABEL"
    return 0
  fi
  case "$(stillwater_platform)" in
    darwin) STILLWATER_OS_LABEL=macos ;;
    windows) STILLWATER_OS_LABEL=windows ;;
    *)
      if [[ -f /etc/os-release ]]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        STILLWATER_OS_LABEL="linux/${ID:-linux}"
      else
        STILLWATER_OS_LABEL=linux
      fi
      ;;
  esac
  printf '%s' "$STILLWATER_OS_LABEL"
}

stillwater_init_paths() {
  if [[ -n "${STILLWATER_HOME:-}" ]]; then
    HOME="$STILLWATER_HOME"
    export HOME
    XDG_CONFIG_HOME="$HOME/.config"
    XDG_DATA_HOME="$HOME/.local/share"
    APPDATA="$HOME/AppData/Roaming"
    LOCALAPPDATA="$HOME/AppData/Local"
    # These name the real app's folders, outside the throwaway home.
    unset T3CODE_HOME SPICETIFY_CONFIG
  fi
  : "${XDG_CONFIG_HOME:=$HOME/.config}"
  : "${XDG_DATA_HOME:=$HOME/.local/share}"
  : "${APPDATA:=$HOME/AppData/Roaming}"
  : "${LOCALAPPDATA:=$HOME/AppData/Local}"
  export XDG_CONFIG_HOME XDG_DATA_HOME APPDATA LOCALAPPDATA
  STILLWATER_SUPPORT="$HOME/Library/Application Support"
}

# The Documents folder PowerShell loads its profile from. OneDrive and the folder's own settings can
# move it away from the home, and Windows knows where it is.
stillwater_documents() {
  local dir=""
  if [[ -z "${STILLWATER_HOME:-}" && "$(stillwater_platform)" == windows ]] && stillwater_has_cmd cygpath; then
    dir="$(cygpath -u --folder 5 2>/dev/null || true)"
  fi
  printf '%s\n' "${dir:-$HOME/Documents}"
}

stillwater_has_cmd() {
  command -v "$1" >/dev/null 2>&1
}

stillwater_any_cmd() {
  local name
  for name in "$@"; do
    if stillwater_has_cmd "$name"; then
      return 0
    fi
  done
  return 1
}

stillwater_any_dir() {
  local dir
  for dir in "$@"; do
    if [[ -d "$dir" ]]; then
      return 0
    fi
  done
  return 1
}

# Tells the user something at the end of the run. install.sh hides what adapters print while it draws.
stillwater_note() {
  if [[ -d "${STILLWATER_NOTES:-}" ]]; then
    printf '%s\n' "$1" >"$(mktemp "$STILLWATER_NOTES/note.XXXXXX")"
  else
    printf '%s\n' "$1" >&2
  fi
}

stillwater_check_config() {
  local file
  for file in "$@"; do
    if [[ -e "$file" || -L "$file" ]]; then
      if [[ ! -f "$file" || ! -r "$file" ]] || ! : <"$file"; then
        stillwater_note "Cannot read $file as a regular file. Check its permissions and links."
        return 1
      fi
    fi
  done
}

stillwater_target() {
  local file="$1" link hops=0
  while [[ -L "$file" ]]; do
    (( hops < 40 )) || return 1
    link="$(readlink "$file")" || return 1
    if [[ "$link" == /* || "$file" != */* ]]; then file="$link"; else file="${file%/*}/$link"; fi
    hops=$((hops + 1))
  done
  printf '%s\n' "$file"
}

# Publish a complete snapshot without replacing a backup another install just made.
stillwater_backup() {
  local file copy last="" tmp i=0
  stillwater_check_config "$1" || return 1
  file="$(stillwater_target "$1")" || return 1
  [[ -f "$file" ]] || return 0
  copy="$file.bak"
  while [[ -e "$copy" || -L "$copy" ]]; do
    last="$copy"
    i=$((i + 1))
    copy="$file.bak.$i"
  done
  if [[ -f "$last" && ! -L "$last" ]] && cmp -s "$file" "$last"; then return 0; fi
  if ! tmp="$(mktemp "$file.bak.XXXXXX")"; then
    stillwater_note "Cannot create a backup beside $file. Check the folder permissions."
    return 1
  fi
  # exFAT has no hard links. Reserve the name exclusively before moving the copy.
  if ! cp -p "$file" "$tmp" || { ! ln "$tmp" "$copy" 2>/dev/null &&
      ! (set -C; : >"$copy" && mv -f "$tmp" "$copy"); }; then
    rm -f "$tmp"
    stillwater_note "Could not back up $file, so Stillwater left it alone."
    return 1
  fi
  rm -f "$tmp"
  stillwater_note "Kept your config as $copy"
}

stillwater_write_back() {
  local tmp="$1" dest stage
  stillwater_check_config "$2" || { rm -f "$tmp"; return 1; }
  dest="$(stillwater_target "$2")" || { rm -f "$tmp"; return 1; }
  if cmp -s "$tmp" "$dest"; then rm -f "$tmp"; return 0; fi
  if [[ -f "$dest" && ( ! -w "$dest" || ( ! -O "$dest" && "$EUID" != 0 ) ) ]]; then
    stillwater_note "Cannot write $dest. Check its permissions."
    rm -f "$tmp"
    return 1
  fi
  if [[ -f "$dest" ]]; then
    stillwater_backup "$dest" || { rm -f "$tmp"; return 1; }
  fi
  if ! stage="$(mktemp "$dest.tmp.XXXXXX")" ||
     { [[ -f "$dest" ]] && ! cp -p "$dest" "$stage"; } ||
     ! cat "$tmp" >"$stage" || ! mv -f "$stage" "$dest"; then
    rm -f "$tmp" "$stage"
    stillwater_note "Could not replace $dest, so Stillwater left it alone."
    return 1
  fi
  rm -f "$tmp"
}

# Prints json, jsonc (comments or trailing commas), or nothing when FILE does not parse.
stillwater_json_kind() {
  LC_ALL=C awk '
    function pop() { depth--; want = depth ? "next" : "eof" }
    { text = text $0 "\n" }
    END {
      kind = "json"; want = "value"; depth = 0; n = length(text)
      for (i = substr(text, 1, 3) == "\357\273\277" ? 4 : 1; i <= n; i++) {
        c = substr(text, i, 1)
        if (c == " " || c == "\t" || c == "\r" || c == "\n") continue
        two = substr(text, i, 2)
        if (two == "//") { while (i <= n && substr(text, i, 1) != "\n") i++; kind = "jsonc"; continue }
        if (two == "/*") {
          for (i += 2; i <= n && substr(text, i, 2) != "*/"; i++) ;
          if (i > n) exit
          i++; kind = "jsonc"; continue
        }
        if (want == "eof") exit
        if (want == "colon") { if (c != ":") exit; want = "value"; continue }
        if (want == "next") {
          if (c == ",") { want = stack[depth] == "{" ? "key" : "value"; comma = 1; continue }
          if (c == "}" && stack[depth] == "{" || c == "]" && stack[depth] == "[") { pop(); continue }
          exit
        }
        if (c == "}" && want == "key" || c == "]" && want == "value" && depth && stack[depth] == "[" && (comma || first)) {
          if (comma) kind = "jsonc"
          comma = first = 0; pop(); continue
        }
        comma = first = 0
        if (c == "\"") {
          for (i++; i <= n; i++) {
            d = substr(text, i, 1)
            if (d == "\"") break
            if (d < " ") exit
            if (d == "\\") {
              i++; d = substr(text, i, 1)
              if (d == "u") { if (substr(text, i + 1, 4) !~ /^[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]$/) exit; i += 4 }
              else if (d == "" || index("\"\\/bfnrt", d) == 0) exit
            }
          }
          if (i > n) exit
          want = want == "key" ? "colon" : "next"
          if (!depth) want = "eof"
          continue
        }
        if (want == "key") exit
        if (c == "{" || c == "[") { stack[++depth] = c; want = c == "{" ? "key" : "value"; first = 1; continue }
        s = i
        while (i < n && substr(text, i + 1, 1) ~ /[-+.0-9A-Za-z]/) i++
        word = substr(text, s, i - s + 1)
        if (word != "true" && word != "false" && word != "null" && word !~ /^-?(0|[1-9][0-9]*)([.][0-9]+)?([eE][-+]?[0-9]+)?$/) exit
        want = depth ? "next" : "eof"
      }
      if (want == "eof") print kind
    }' "$1"
}

# grep returns 1 for whitespace alone and 2 for a read failure.
stillwater_json_empty() {
  local status
  [[ -f "$1" ]] || return 0
  grep -q '[^[:space:]]' "$1" && return 1
  status=$?
  if [[ "$status" != 1 ]]; then
    stillwater_note "Cannot read $1. Check its permissions."
    return 2
  fi
}

# Validate the candidate before publishing it. Strict JSON must stay strict.
stillwater_write_json() {
  local tmp="$1" dest="$2" before=json after
  if cmp -s "$tmp" "$dest"; then rm -f "$tmp"; return 0; fi
  if ! stillwater_json_empty "$dest"; then
    before="$(stillwater_json_kind "$dest")" || before=""
  fi
  after="$(stillwater_json_kind "$tmp")" || after=""
  if [[ -z "$before" || -z "$after" || "$before" == json && "$after" != json ]]; then
    rm -f "$tmp"
    stillwater_note "$dest is not valid JSON before or after the change, so Stillwater left it alone."
    return 1
  fi
  stillwater_write_back "$tmp" "$dest"
}

# Prints a carriage return when FILE has Windows line ends, for the lines we add to it.
stillwater_cr() {
  local line=""
  IFS= read -r line <"$1" || true
  if [[ "$line" == *$'\r' ]]; then printf '\r'; fi
}

# Puts LINE in place of every "KEY = value" line that starts a line of FILE. With `add`, a file
# without the key gets LINE at the top. BINMODE keeps Git Bash from dropping Windows line ends.
stillwater_set_line() {
  local file="$1" key="$2" line="$3" mode="${4:-replace}"
  local tmp newline=1 add=0 bom=$'\357\273\277'
  stillwater_check_config "$file" || return 1
  if ! LC_ALL=C grep -Eq "^($bom)?$key[[:space:]]*=" "$file"; then
    [[ "$mode" == add ]] || return 0
    add=1
  fi
  tmp="$(mktemp)" || return 1
  if [[ -n "$(tail -c 1 "$file")" ]]; then newline=0; fi
  LC_ALL=C LINE="$line" awk -v BINMODE=3 -v key="$key" -v newline="$newline" -v add="$add" '
    NR == 1 {
      if (substr($0, 1, 3) == "\357\273\277") { printf "%s", substr($0, 1, 3); $0 = substr($0, 4) }
      if (add) printf "%s%s\n", ENVIRON["LINE"], (/\r$/ ? "\r" : "")
    }
    NR > 1 { printf "\n" }
    $0 ~ ("^" key "[[:space:]]*=") { $0 = ENVIRON["LINE"] (/\r$/ ? "\r" : "") }
    { printf "%s", $0 }
    END {
      if (NR == 0 && add) printf "%s", ENVIRON["LINE"]
      if (newline) printf "\n"
    }' "$file" >"$tmp" || { rm -f "$tmp"; return 1; }
  stillwater_write_back "$tmp" "$file"
}

# Replaces a whole config with ours.
stillwater_replace_config() {
  local src="$1"
  local dest="$2"
  local tmp
  if [[ "${STILLWATER_DRY_RUN:-0}" == 1 || "$src" -ef "$dest" ]]; then
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  tmp="$(mktemp)" || return 1
  cat "$src" >"$tmp" || { rm -f "$tmp"; return 1; }
  stillwater_write_back "$tmp" "$dest"
}

stillwater_append_line() {
  local file="$1" line="$2" pattern="$3" tmp cr=""
  stillwater_check_config "$file" || return 1
  if [[ -f "$file" ]] && grep -Eq "$pattern" "$file"; then return 0; fi
  tmp="$(mktemp)" || return 1
  if [[ -s "$file" ]]; then
    cat "$file" >"$tmp" || { rm -f "$tmp"; return 1; }
    cr="$(stillwater_cr "$file")"
  fi
  if [[ -s "$file" && -n "$(tail -c 1 "$file")" ]]; then
    printf '%s\n%s' "$cr" "$line" >>"$tmp" || { rm -f "$tmp"; return 1; }
  else
    printf '%s%s\n' "$line" "$cr" >>"$tmp" || { rm -f "$tmp"; return 1; }
  fi
  stillwater_write_back "$tmp" "$file"
}

stillwater_json_set() {
  local file="$1" key="$2" value="$3" mode="${4:-add}"
  local tmp newline
  if [[ "${STILLWATER_DRY_RUN:-0}" == 1 ]]; then
    return 0
  fi
  stillwater_check_config "$file" || return 1
  if stillwater_json_empty "$file"; then
    [[ "$mode" == add ]] || return 0
    mkdir -p "$(dirname "$file")"
    tmp="$(mktemp)" || return 1
    printf '{\n  "%s": %s\n}\n' "$key" "$value" >"$tmp" || { rm -f "$tmp"; return 1; }
    stillwater_write_json "$tmp" "$file"
    return
  else
    [[ $? == 1 ]] || return 1
  fi
  tmp="$(mktemp)" || return 1
  newline=1
  if [[ -n "$(tail -c 1 "$file")" ]]; then newline=0; fi
  if ! LC_ALL=C VALUE="$value" awk -v BINMODE=3 -v key="$key" -v mode="$mode" -v newline="$newline" -v cr="$(stillwater_cr "$file")" '
    { text = text $0 "\n" }
    END {
      value = ENVIRON["VALUE"]
      # A byte order mark stays where it is.
      start = substr(text, 1, 3) == "\357\273\277" ? 4 : 1
      n = length(text); depth = 0; open = 0; first = 0; want = 0; from = 0; to = 0
      for (i = start; i <= n; i++) {
        c = substr(text, i, 1)
        if (c == " " || c == "\t" || c == "\r" || c == "\n") continue
        two = substr(text, i, 2)
        if (two == "//") { while (i <= n && substr(text, i, 1) != "\n") i++; continue }
        if (two == "/*") { i += 2; while (i <= n && substr(text, i, 2) != "*/") i++; i++; continue }
        if (!open && c != "{" || want && (c == "}" || c == ",")) exit 1
        if (open && !first) first = c
        if (want && c != ":") {
          if (c == "{" || c == "[") want = 0
          else from = i
        }
        if (c == "\"") {
          s = i
          for (i++; i <= n; i++) {
            d = substr(text, i, 1)
            if (d == "\\") i++
            else if (d == "\"") break
          }
          if (from) { to = i; break }
          name = depth == 1 ? substr(text, s + 1, i - s - 1) : ""
          continue
        }
        if (from) {
          while (i < n && substr(text, i + 1, 1) !~ /[,}\/ \t\r\n]/) i++
          to = i; break
        }
        if (c == ":") { if (depth == 1 && name == key) want = seen = 1; name = ""; continue }
        if (c == "{" || c == "[") { depth++; if (c == "{" && depth == 1 && !open) open = i }
        else if (c == "}" || c == "]") { depth-- }
        want = 0
      }
      if (from) out = substr(text, 1, from - 1) value substr(text, to + 1)
      else if (!open || depth != 0) exit 1
      else if (mode == "add" && !seen) {
        out = substr(text, 1, open) cr "\n  \"" key "\": " value (first == "}" ? "" : ",")
        rest = substr(text, open + 1)
        out = out (first == "}" && rest ~ /^[ \t]*}/ ? cr "\n" : "") rest
      } else out = text
      if (!newline) out = substr(out, 1, length(out) - 1)
      printf "%s", out
    }' "$file" >"$tmp"; then
    rm -f "$tmp"
    stillwater_note "$file is not a JSON object, so Stillwater left it alone."
    return 1
  fi
  stillwater_write_json "$tmp" "$file"
}

stillwater_copy_tree() {
  local src="$1"
  local dest="$2"
  if [[ "${STILLWATER_DRY_RUN:-0}" == 1 || "$src" -ef "$dest" ]]; then
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  rm -rf "$dest"
  mkdir -p "$dest"
  cp -a "$src"/. "$dest"/
}

# A destination linked to this checkout already holds the file.
stillwater_copy_file() {
  local src="$1"
  local dest="$2"
  if [[ "${STILLWATER_DRY_RUN:-0}" == 1 || "$src" -ef "$dest" ]]; then
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  cp -a "$src" "$dest"
}

stillwater_version() {
  if [[ -n "${STILLWATER_VERSION:-}" ]]; then
    printf '%s' "$STILLWATER_VERSION"
    return 0
  fi
  local file="${STILLWATER_ROOT}/palette.json"
  STILLWATER_VERSION="$(sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$file" | head -n 1)"
  printf '%s' "$STILLWATER_VERSION"
}

# Reads the palette in this shell: with a process per color this took 1 s in Git Bash.
stillwater_load_theme_ansi() {
  local line name hex ansi
  SW_RESET="" SW_ACCENT="" SW_ACCENT_HOVER="" SW_ACCENT_DEEP="" SW_TEXT="" SW_MUTED="" SW_WARM="" SW_WARN="" SW_ERROR=""
  if [[ -n "${NO_COLOR:-}" || "${TERM:-}" == dumb ]]; then
    return 0
  fi
  SW_RESET=$'\033[0m'
  while IFS= read -r line; do
    [[ "$line" =~ ^[[:space:]]*\"([A-Za-z]+)\"[[:space:]]*:[[:space:]]*\"#([0-9A-Fa-f]{6})\" ]] || continue
    name="${BASH_REMATCH[1]}" hex="${BASH_REMATCH[2]}"
    printf -v ansi '\033[38;2;%d;%d;%dm' "$((16#${hex:0:2}))" "$((16#${hex:2:2}))" "$((16#${hex:4:2}))"
    case "$name" in
      accent) : "${SW_ACCENT:=$ansi}" ;;
      accentHover) : "${SW_ACCENT_HOVER:=$ansi}" ;;
      accentDeep) : "${SW_ACCENT_DEEP:=$ansi}" ;;
      text) : "${SW_TEXT:=$ansi}" ;;
      textMuted) : "${SW_MUTED:=$ansi}" ;;
      warm) : "${SW_WARM:=$ansi}" ;;
      warning) : "${SW_WARN:=$ansi}" ;;
      error) : "${SW_ERROR:=$ansi}" ;;
    esac
  done <"$STILLWATER_ROOT/palette.json"
}

stillwater_vscode_ext_id() {
  printf 'kayzel.stillwater-theme-%s\n' "$(stillwater_version)"
}

stillwater_retire_vscode_extensions() {
  local parent="$1"
  local keep="$2"
  local dir
  if [[ "${STILLWATER_DRY_RUN:-0}" == 1 ]]; then
    return 0
  fi
  [[ -d "$parent" ]] || return 0
  for dir in "$parent"/kayzel.stillwater-theme-*; do
    [[ -e "$dir" ]] || continue
    if [[ "$(basename "$dir")" != "$keep" ]]; then
      rm -rf "$dir"
    fi
  done
}

# Writes the extension into extensions.json beside the ones already there, and clears it from .obsolete.
stillwater_register_vscode_extension() {
  local dest="$1"
  local id="kayzel.stillwater-theme"
  local folder root json obsolete tmp path entry
  if [[ "${STILLWATER_DRY_RUN:-0}" == 1 ]]; then
    return 0
  fi
  folder="$(basename "$dest")"
  root="$(dirname "$dest")"
  json="$root/extensions.json"
  obsolete="$root/.obsolete"
  stillwater_check_config "$obsolete" "$json" || return 1
  mkdir -p "$root"
  if [[ -f "$obsolete" ]] && grep -q 'kayzel.stillwater-theme-' "$obsolete"; then
    tmp="$(mktemp)" || return 1
    # The whole file at once, because the comma before our entry can sit on the line above.
    local newline=1
    if [[ -n "$(tail -c 1 "$obsolete")" ]]; then newline=0; fi
    awk -v BINMODE=3 -v newline="$newline" '{ text = text $0 "\n" }
      END {
        ws = "[ \t\r\n]*"; ours = "\"kayzel[.]stillwater-theme-[^\"]+\"" ws ":" ws "true"
        gsub("," ws ours, "", text); gsub(ours ws ",?" ws, "", text)
        printf "%s", newline ? text : substr(text, 1, length(text) - 1)
      }' "$obsolete" >"$tmp" || { rm -f "$tmp"; return 1; }
    stillwater_write_json "$tmp" "$obsolete" || return 1
  fi
  path="${dest//\\//}"
  if [[ "$path" =~ ^/?([A-Za-z]):?/(.*)$ && "$(stillwater_platform)" == windows ]]; then
    path="/$(printf '%s' "${BASH_REMATCH[1]}" | tr '[:upper:]' '[:lower:]'):/${BASH_REMATCH[2]}"
  fi
  entry="$(printf '{"identifier":{"id":"%s"},"version":"%s","location":{"$mid":1,"path":"%s","scheme":"file"},"relativeLocation":"%s","metadata":{"installedTimestamp":%s000,"pinned":true,"source":"vsix","isPreReleaseVersion":false,"hasPreReleaseVersion":false}}' \
    "$id" "$(stillwater_version)" "$path" "$folder" "$(date +%s)")"
  if stillwater_json_empty "$json"; then
    tmp="$(mktemp)" || return 1
    printf '[%s]\n' "$entry" >"$tmp" || { rm -f "$tmp"; return 1; }
    stillwater_write_json "$tmp" "$json"
    return
  else
    [[ $? == 1 ]] || return 1
  fi
  # Already registered. Only the install time would change.
  if grep -qF -- "${entry%%,\"metadata\"*}" "$json"; then
    return 0
  fi
  tmp="$(mktemp)" || return 1
  # Splits the array at its top-level commas and drops the entry that carries our id.
  local end=""
  if [[ -z "$(tail -c 1 "$json")" ]]; then end=$'\n'; fi
  if ! LC_ALL=C ENDING="$end" ENTRY="$entry" awk -v BINMODE=3 '
    function keep() {
      if (item ~ /[^ \t\r\n]/ && item !~ /"identifier"[ \t\r\n]*:[ \t\r\n]*\{[ \t\r\n]*"id"[ \t\r\n]*:[ \t\r\n]*"kayzel[.]stillwater-theme"/) out = out item ","
      item = ""
    }
    { text = text $0 "\n" }
    END {
      n = length(text); depth = 0
      for (i = substr(text, 1, 3) == "\357\273\277" ? 4 : 1; i <= n; i++) {
        c = substr(text, i, 1)
        if (quoted) {
          item = item c
          if (c == "\\") { i++; item = item substr(text, i, 1) }
          else if (c == "\"") quoted = 0
          continue
        }
        if (depth == 0) {
          if (c ~ /[ \t\r\n]/) continue
          if (c != "[") exit 1
          prefix = substr(text, 1, i); depth = 1; array = 1
          continue
        }
        if (c == "\"") quoted = 1
        if (c == "{" || c == "[") depth++
        else if (c == "}" || c == "]") { depth--; if (depth == 0) break }
        if (depth == 1 && c == ",") { keep(); continue }
        item = item c
      }
      if (!array || depth != 0) exit 1
      match(item, /[ \t\r\n]*$/)
      tail = substr(item, RSTART) substr(text, i, length(text) - i)
      item = substr(item, 1, RSTART - 1)
      keep()
      printf "%s%s%s%s%s", prefix, out, ENVIRON["ENTRY"], tail, ENVIRON["ENDING"]
    }' "$json" >"$tmp"; then
    rm -f "$tmp"
    stillwater_note "$json is not a JSON list, so Stillwater left it alone."
    return 1
  fi
  stillwater_write_json "$tmp" "$json"
}

stillwater_run() {
  if [[ "${STILLWATER_DRY_RUN:-0}" == 1 ]]; then
    return 0
  fi
  "$@" >/dev/null 2>&1
}

stillwater_id_wanted() {
  local id="$1"
  shift
  if [[ $# -eq 0 ]]; then
    return 0
  fi
  local item
  for item in "$@"; do
    if [[ "$item" == "$id" ]]; then
      return 0
    fi
  done
  return 1
}

# Status rows are id|label|app|theme|note|dest|bases|base. An adapter with base
# themes sets SW_STATUS_BASES ("key=Label,key=Label") and SW_STATUS_BASE (the
# installed or default key) before it prints; theme is the state of that base.
stillwater_print_status() {
  local id="$1"
  local label="$2"
  local app="$3"
  local theme="$4"
  local note="${5:-}"
  local dest="${6:-}"
  printf '%s|%s|%s|%s|%s|%s|%s|%s\n' "$id" "$label" "$app" "$theme" "$note" "$dest" \
    "${SW_STATUS_BASES:-}" "${SW_STATUS_BASE:-}"
}

# Prints the key of each base in a "key=Label,key=Label" spec, one per line.
stillwater_base_keys() {
  local spec="$1" part
  local IFS=','
  for part in $spec; do
    [[ -n "$part" ]] && printf '%s\n' "${part%%=*}"
  done
}

stillwater_base_label() {
  local spec="$1" key="$2" part
  local IFS=','
  for part in $spec; do
    if [[ "${part%%=*}" == "$key" ]]; then
      printf '%s' "${part#*=}"
      return 0
    fi
  done
  return 1
}

stillwater_base_valid() {
  [[ -n "$2" ]] && stillwater_base_label "$1" "$2" >/dev/null
}

# Reads the "@base key" stamp an adapter writes into its installed file.
stillwater_peek_base() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  sed -n 's/.*@base[[:space:]]\{1,\}\([a-z0-9-]\{1,\}\).*/\1/p' "$file" | head -n 1
}

stillwater_display_path() {
  local path="$1"
  local home="${HOME:-}"
  local base=""
  if [[ -z "$path" ]]; then
    return 0
  fi
  path="${path//\\//}"
  path="${path%/}"
  home="${home//\\//}"
  home="${home%/}"
  # A process per row, so only for a path Git Bash cannot compare as it is.
  if [[ "$path$home" == *:* ]] && stillwater_has_cmd cygpath; then
    path="$(cygpath -u "$path" 2>/dev/null || printf '%s' "$path")"
    path="${path%/}"
    if [[ -n "$home" ]]; then
      home="$(cygpath -u "$home" 2>/dev/null || printf '%s' "$home")"
      home="${home%/}"
    fi
  fi
  base="${path##*/}"
  if [[ "$base" == *.* ]]; then
    path="${path%/*}"
  fi
  if [[ -n "$home" && ( "$path" == "$home" || "$path" == "$home"/* ) ]]; then
    printf '~%s' "${path#"$home"}"
    return 0
  fi
  printf '%s' "$path"
}

stillwater_tty_size() {
  { stty size </dev/tty; } 2>/dev/null || true
}

# Sets SW_COLS and SW_LINES from the controlling terminal. stty reads the live
# size; COLUMNS is often stale or missing in a script.
stillwater_term_size() {
  local size="" rows="" cols=""
  size="$(stillwater_tty_size)"
  if [[ "$size" =~ ^([0-9]+)\ ([0-9]+)$ ]]; then
    rows="${BASH_REMATCH[1]}"
    cols="${BASH_REMATCH[2]}"
  fi
  if [[ -z "$cols" || "$cols" -eq 0 ]]; then
    cols="${COLUMNS:-}"
    if [[ -z "$cols" ]] && stillwater_has_cmd tput; then
      cols="$(tput cols 2>/dev/null || true)"
    fi
  fi
  if [[ -z "$rows" || "$rows" -eq 0 ]]; then
    rows="${LINES:-}"
    if [[ -z "$rows" ]] && stillwater_has_cmd tput; then
      rows="$(tput lines 2>/dev/null || true)"
    fi
  fi
  [[ "$cols" =~ ^[0-9]+$ && "$cols" -ge 20 ]] || cols=80
  [[ "$rows" =~ ^[0-9]+$ && "$rows" -ge 6 ]] || rows=24
  SW_COLS="$cols"
  SW_LINES="$rows"
}

stillwater_term_cols() {
  stillwater_term_size
  printf '%s' "$SW_COLS"
}

stillwater_fit_left() {
  local s="$1"
  local max="$2"
  local len=${#s}
  if [[ -z "$s" || "$max" -le 0 ]]; then
    return 0
  fi
  if [[ "$len" -le "$max" ]]; then
    printf '%s' "$s"
    return 0
  fi
  if [[ "$max" -le 1 ]]; then
    printf '…'
    return 0
  fi
  printf '…%s' "${s:$((len - max + 1))}"
}

stillwater_next_step() {
  case "$1" in
    cursor | vscode | vscode-insiders | vscodium | code-oss | windsurf)
      printf 'Set Color Theme to Stillwater.'
      ;;
    zed)
      printf 'Set the theme to Stillwater.'
      ;;
    helix)
      printf 'Set theme to stillwater in config.toml.'
      ;;
    neovim)
      printf 'Run :colorscheme stillwater.'
      ;;
    sublime)
      printf 'Set Color Scheme to Stillwater.'
      ;;
    vencord)
      printf 'Enable Stillwater in Vencord themes.'
      ;;
    equicord)
      printf 'Enable Stillwater in Equicord themes.'
      ;;
    t3)
      printf 'Select Stillwater in T3 Code.'
      ;;
    spicetify)
      printf 'Restart Spotify.'
      ;;
    spotifast)
      printf 'Select Stillwater under Settings, Appearance, Theme.'
      ;;
    ryoku)
      printf 'Select Stillwater in Ryoku.'
      ;;
    obsidian)
      printf 'Set the Appearance theme to Stillwater.'
      ;;
    prism)
      printf 'Set the Widgets theme to Stillwater.'
      ;;
    kitty)
      printf 'Reload Kitty to apply Stillwater.'
      ;;
    ghostty)
      printf 'Set theme = Stillwater in Ghostty config.'
      ;;
    rex)
      printf 'Restart Rex.'
      ;;
    harbor)
      printf 'Import Stillwater.harborstyle under Settings, Theme & appearance.'
      ;;
    btop)
      printf 'Set color_theme to stillwater in btop.conf.'
      ;;
    fastfetch)
      printf 'Open a new shell.'
      ;;
    windows-terminal)
      printf 'Set the color scheme to Stillwater.'
      ;;
    starship)
      printf 'Open a new PowerShell tab.'
      ;;
  esac
}

# Dest stamps where adapters keep one: JSON/TOML "1.0.0", CSS @version, ini "; version".
# Skips unquoted integers (T3 schema "version": 1) and schema_version.
stillwater_peek_version() {
  local path="$1"
  local file="" cand
  if [[ -f "$path" ]]; then
    file="$path"
  elif [[ -d "$path" ]]; then
    for cand in \
      "$path/package.json" \
      "$path/extension.toml" \
      "$path/color.ini" \
      "$path/Stillwater.theme.css" \
      "$path/meta.json" \
      "$path/manifest.json" \
      "$path/theme.json" \
      "$path/stillwater.json"; do
      if [[ -f "$cand" ]]; then
        file="$cand"
        break
      fi
    done
  fi
  [[ -n "$file" && -f "$file" ]] || return 0
  awk '
    function number(line) { return match(line, /[0-9]+[.][0-9][0-9.]*/) ? substr(line, RSTART, RLENGTH) : "" }
    /^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"[0-9]+[.][0-9][0-9.]*"/ { json = number($0); exit }
    toml == "" && /^[[:space:]]*version[[:space:]]*=[[:space:]]*"[0-9]+[.][0-9][0-9.]*"/ { toml = number($0) }
    css == "" && match($0, /@version[[:space:]]+[0-9]+[.][0-9][0-9.]*/) { css = number(substr($0, RSTART)) }
    ini == "" && /^[[:space:]]*[;#][[:space:]]*version[[:space:]]+[0-9]+[.][0-9][0-9.]*/ { ini = number($0) }
    END { printf "%s", json != "" ? json : toml != "" ? toml : css != "" ? css : ini }
  ' "$file"
}

stillwater_status_note() {
  local state="$1"
  local installed="${2:-}"
  local wanted
  wanted="$(stillwater_version)"
  case "$state" in
    update)
      if [[ -n "$installed" && "$installed" != "$wanted" ]]; then
        printf '%s to %s' "$installed" "$wanted"
      else
        printf 'Modified'
      fi
      ;;
  esac
}

stillwater_print_copy_status() {
  local id="$1"
  local label="$2"
  local app="$3"
  local state="$4"
  shift 4
  local dest_show=""
  local installed="" path
  for path in "$@"; do
    [[ -n "$path" ]] || continue
    if [[ -z "$dest_show" ]]; then
      dest_show="$path"
    fi
    # Only an update names the installed version.
    [[ "$state" == update ]] || break
    installed="$(stillwater_peek_version "$path")"
    if [[ -n "$installed" ]]; then
      break
    fi
  done
  stillwater_print_status "$id" "$label" "$app" "$state" "$(stillwater_status_note "$state" "$installed")" "$dest_show"
}

# Found apps first, then by action, then by name. sort -f folds case, so no row
# forks tr to lowercase its label.
stillwater_sort_status() {
  local id label app theme note dest bases base group action
  while IFS='|' read -r id label app theme note dest bases base; do
    [[ -n "$id" ]] || continue
    case "$app" in
      found) group=0 ;;
      skip) group=1 ;;
      *) group=2 ;;
    esac
    case "$theme" in
      update) action=0 ;;
      none) action=1 ;;
      current) action=2 ;;
      *) action=3 ;;
    esac
    printf '%s\t%s|%s|%s|%s|%s|%s|%s|%s\n' "${group}${action}${label}" "$id" "$label" "$app" "$theme" "$note" "$dest" "$bases" "$base"
  done | LC_ALL=C sort -f -t $'\t' -k1,1 | cut -f2-
}

# The version stamps version.ts writes. A release that changes nothing else in a
# file rewrites only these, so a copy that differs from its source only here is
# still current.
stillwater_unstamped() {
  sed -E \
    -e 's/^([[:space:]]*("version"[[:space:]]*:[[:space:]]*"|version[[:space:]]*=[[:space:]]*"|[;#*][[:space:]]*version[[:space:]]+))[0-9]+\.[0-9]+\.[0-9]+/\10.0.0/' \
    -e 's/(@version[[:space:]]+)[0-9]+\.[0-9]+\.[0-9]+/\10.0.0/' "$1"
}

stillwater_same_file() {
  local src="$1"
  local dest="$2"
  [[ -f "$src" && -f "$dest" ]] || return 1
  if stillwater_has_cmd cmp; then
    cmp -s "$src" "$dest" && return 0
  elif [[ "$(wc -c <"$src")" == "$(wc -c <"$dest")" && "$(cksum <"$src")" == "$(cksum <"$dest")" ]]; then
    return 0
  fi
  [[ "$(stillwater_unstamped "$src" | cksum)" == "$(stillwater_unstamped "$dest" | cksum)" ]]
}

stillwater_iter_files() {
  local dir="$1"
  local entry
  local saved
  saved="$(shopt -p nullglob)"
  shopt -s nullglob
  for entry in "$dir"/*; do
    if [[ -d "$entry" ]]; then
      stillwater_iter_files "$entry"
    elif [[ -f "$entry" ]]; then
      printf '%s\n' "$entry"
    fi
  done
  eval "$saved"
}

stillwater_same_tree() {
  local src="$1"
  local dest="$2"
  local file rel
  [[ -d "$src" && -d "$dest" ]] || return 1
  while IFS= read -r file; do
    [[ -n "$file" ]] || continue
    rel="${file#"$src"/}"
    stillwater_same_file "$file" "$dest/$rel" || return 1
  done < <(stillwater_iter_files "$src")
  return 0
}

stillwater_copy_state() {
  local src="$1"
  local dest="$2"
  if [[ -d "$src" ]]; then
    if [[ ! -d "$dest" ]]; then
      echo none
      return
    fi
    if stillwater_same_tree "$src" "$dest"; then
      echo current
    else
      echo update
    fi
    return
  fi
  if [[ ! -f "$dest" ]]; then
    echo none
    return
  fi
  if stillwater_same_file "$src" "$dest"; then
    echo current
  else
    echo update
  fi
}

stillwater_merge_theme_state() {
  local any_current=0
  local any_update=0
  local any_none=0
  local s
  if [[ $# -eq 0 ]]; then
    echo none
    return
  fi
  for s in "$@"; do
    case "$s" in
      current) any_current=1 ;;
      update) any_update=1 ;;
      *) any_none=1 ;;
    esac
  done
  if [[ "$any_update" == 1 ]]; then
    echo update
  elif [[ "$any_current" == 1 && "$any_none" == 1 ]]; then
    echo update
  elif [[ "$any_current" == 1 ]]; then
    echo current
  else
    echo none
  fi
}

stillwater_payload_state() {
  local states=()
  while [[ $# -ge 2 ]]; do
    states+=("$(stillwater_copy_state "$1" "$2")")
    shift 2
  done
  if [[ ${#states[@]} -eq 0 ]]; then
    echo none
    return
  fi
  stillwater_merge_theme_state "${states[@]}"
}

stillwater_vscode_payload_state() {
  local src="$1"
  local dest="$2"
  local parent keep state old oldver
  parent="${dest%/*}"
  keep="${dest##*/}"
  state=none
  if [[ -d "$dest" ]]; then
    state="$(stillwater_payload_state "$src/package.json" "$dest/package.json" "$src/themes" "$dest/themes")"
  fi
  if [[ "$state" == current ]]; then
    printf '%s|\n' current
    return
  fi
  if [[ "$state" == update ]]; then
    printf '%s|%s\n' update "$(stillwater_status_note update "$(stillwater_peek_version "$dest/package.json")")"
    return
  fi
  for old in "$parent"/kayzel.stillwater-theme-*; do
    [[ -e "$old" ]] || continue
    if [[ "${old##*/}" != "$keep" ]]; then
      if [[ "$(stillwater_payload_state "$src/package.json" "$old/package.json" "$src/themes" "$old/themes")" == current ]]; then
        printf '%s|\n' current
        return
      fi
      oldver="$(stillwater_peek_version "$old/package.json")"
      if [[ -z "$oldver" ]]; then
        oldver="$(basename "$old")"
        oldver="${oldver#kayzel.stillwater-theme-}"
      fi
      printf '%s|%s\n' update "$(stillwater_status_note update "$oldver")"
      return
    fi
  done
  printf '%s|\n' none
}
