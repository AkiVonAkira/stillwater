#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || pwd)"

# Run without a checkout (bash -c "$(curl ...)"): download the repo to a temp folder, run its
# installer, and delete the folder.
if [[ ! -f "$ROOT/install/lib.sh" ]]; then
  ref="${STILLWATER_REF:-main}"
  url="${STILLWATER_ARCHIVE:-https://github.com/AkiVonAkira/stillwater/archive/refs/heads/$ref.tar.gz}"
  command -v curl >/dev/null || { echo "Stillwater needs curl to download itself." >&2; exit 1; }
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  echo "Downloading Stillwater ($ref)..." >&2
  curl -fsSL "$url" | tar -xz -C "$tmp" --strip-components=1
  status=0
  bash "$tmp/install.sh" "$@" || status=$?
  exit "$status"
fi

export STILLWATER_ROOT="$ROOT"
# shellcheck source=install/lib.sh
source "$ROOT/install/lib.sh"
# shellcheck source=install/picker.sh
source "$ROOT/install/picker.sh"
stillwater_init_paths
# The adapters inherit it, so they do not each read palette.json again.
STILLWATER_VERSION=""
stillwater_version >/dev/null
export STILLWATER_VERSION

usage() {
  cat <<'EOF'
Install Stillwater into apps found on this OS. Missing apps are dimmed.

  bash install.sh                 interactive picker, default
  bash install.sh --all           every found adapter, for agents
  bash install.sh --list [app]
  bash install.sh --dry-run --all
  bash install.sh cursor t3
  bash install.sh vencord:comfy   pick a base theme
EOF
}

LIST=0
INTERACTIVE=0
ALL=0
ONLY=()
STILLWATER_DRY_RUN=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --list)
      LIST=1
      shift
      ;;
    --dry-run)
      STILLWATER_DRY_RUN=1
      shift
      ;;
    --interactive)
      INTERACTIVE=1
      shift
      ;;
    --all)
      ALL=1
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    --)
      shift
      break
      ;;
    -*)
      echo "Unknown flag: $1" >&2
      usage >&2
      exit 1
      ;;
    *)
      ONLY+=("$1")
      shift
      ;;
  esac
done

export STILLWATER_DRY_RUN

if [[ "$ALL" == 1 && ${#ONLY[@]} -gt 0 ]]; then
  echo "Use --all or adapter ids, not both." >&2
  exit 1
fi

BASH_EXE="${BASH:-bash}"

adapter_scripts() {
  local script
  for script in "$ROOT"/*/install.sh; do
    if [[ -f "$script" ]]; then
      printf '%s\n' "$script"
    fi
  done | sort
}

# Runs every adapter's status at once and keeps the result, with the adapter
# that printed each id, so nothing asks the adapters twice. Call these in the
# main shell.
STATUS_LOADED=0
STATUS_ALL=0
STATUS_ROWS=""
STATUS_OWNERS=""
STATUS_DIR=""
STATUS_SCRIPTS=()

# A named app asks only the adapters that mention it, because 21 of them take 5 s in Git Bash.
status_scripts() {
  local item args=()
  if [[ "$STATUS_ALL" == 1 || "$INTERACTIVE" == 1 || ${#ONLY[@]} -eq 0 ]]; then
    adapter_scripts
    return
  fi
  for item in "${ONLY[@]}"; do
    args+=(-e "${item%%:*}")
  done
  grep -lwF "${args[@]}" "$ROOT"/*/install.sh | sort || true
}

start_status() {
  local i line
  [[ "$STATUS_LOADED" == 1 || -n "$STATUS_DIR" ]] && return 0
  STATUS_DIR="$(mktemp -d)"
  while IFS= read -r line; do
    STATUS_SCRIPTS+=("$line")
  done < <(status_scripts)
  for i in "${!STATUS_SCRIPTS[@]}"; do
    {
      "$BASH_EXE" "${STATUS_SCRIPTS[$i]}" status >"$STATUS_DIR/$i.rows" 2>"$STATUS_DIR/$i.err" || true
      : >"$STATUS_DIR/$i.done"
    } &
  done
}

# For the picker: sets SW_POLL_DONE and SW_POLL_TOTAL, and SW_POLL_ROWS, sorted,
# when more adapters have answered.
poll_status() {
  local i line done=0 rows=""
  # The id check may have loaded everything already.
  if [[ "$STATUS_LOADED" == 1 ]]; then
    SW_POLL_DONE=1 SW_POLL_TOTAL=1 SW_POLL_ROWS="$STATUS_ROWS"
    return 0
  fi
  start_status
  for i in "${!STATUS_SCRIPTS[@]}"; do
    [[ -e "$STATUS_DIR/$i.done" ]] || continue
    done=$((done + 1))
    while IFS= read -r line; do
      [[ -n "$line" ]] && rows+="$line"$'\n'
    done <"$STATUS_DIR/$i.rows"
  done
  SW_POLL_TOTAL="${#STATUS_SCRIPTS[@]}"
  if [[ "$done" != "$SW_POLL_DONE" ]]; then
    SW_POLL_DONE="$done"
    SW_POLL_ROWS="$(printf '%s' "$rows" | stillwater_sort_status)"
  fi
}

# `progress` shows the inline count while the adapters answer. `quiet` keeps
# their stderr off a screen the picker owns.
load_status() {
  local i line rows="" owners=""
  [[ "$STATUS_LOADED" == 1 ]] && return 0
  start_status
  if [[ "${1:-}" == progress ]]; then
    stillwater_loading "$STATUS_DIR" "${#STATUS_SCRIPTS[@]}"
  fi
  wait
  for i in "${!STATUS_SCRIPTS[@]}"; do
    if [[ -z "${1:-}" && -s "$STATUS_DIR/$i.err" ]]; then
      cat "$STATUS_DIR/$i.err" >&2
    fi
    while IFS= read -r line; do
      [[ -n "$line" ]] || continue
      rows+="$line"$'\n'
      owners+="${line%%|*}"$'\t'"${STATUS_SCRIPTS[$i]}"$'\n'
    done <"$STATUS_DIR/$i.rows"
  done
  rm -rf "$STATUS_DIR"
  STATUS_ROWS="$(printf '%s' "$rows" | stillwater_sort_status)"
  STATUS_OWNERS="$owners"
  STATUS_LOADED=1
}

collect_status() {
  printf '%s\n' "$STATUS_ROWS"
}

print_list() {
  local paint id label app theme note dest bases base path
  stillwater_load_theme_ansi
  if [[ ! -t 1 ]]; then
    SW_RESET=""
    SW_ACCENT=""
    SW_ACCENT_DEEP=""
    SW_WARN=""
    SW_MUTED=""
    SW_TEXT=""
    SW_WARM=""
  fi
  printf '%sStillwater%s  %s%s  %s%s\n' "$SW_ACCENT" "$SW_RESET" "$SW_WARM" "$(stillwater_os_label)" "$(stillwater_version)" "$SW_RESET"
  while IFS='|' read -r id label app theme note dest bases base; do
    if [[ ${#ONLY[@]} -gt 0 ]] && ! wanted_base "$id" >/dev/null; then continue; fi
    paint="$SW_MUTED"
    if [[ "$app" == found ]]; then
      case "$theme" in
        current) paint="$SW_ACCENT_DEEP" ;;
        update) paint="$SW_WARN" ;;
        *) paint="$SW_ACCENT" ;;
      esac
    fi
    path="$(stillwater_display_path "$dest")"
    printf '  %s%-22s%s  %-8s  %s%-10s%s  %-16s  %-10s  %s%-16s%s  %s%s%s\n' \
      "$paint" "$label" "$SW_RESET" "$app" "$paint" "$theme" "$SW_RESET" "${note:-}" "${base:-}" \
      "$SW_MUTED" "$id" "$SW_RESET" "$SW_MUTED" "$path" "$SW_RESET"
  done < <(collect_status)
}

adapter_for_id() {
  local id="$1" owner script
  while IFS=$'\t' read -r owner script; do
    if [[ "$owner" == "$id" ]]; then
      printf '%s\n' "$script"
      return 0
    fi
  done <<<"$STATUS_OWNERS"
  return 1
}

# Adapter ids may carry a base theme, as vencord:comfy.
unknown_ids() {
  local item id base status known row bases
  if [[ ${#ONLY[@]} -eq 0 ]]; then
    return 0
  fi
  status="$(collect_status)"
  known="$(printf '%s\n' "$status" | cut -d'|' -f1)"
  for item in "${ONLY[@]}"; do
    id="${item%%:*}"
    # Not a pipe into grep -q: it can quit first, and pipefail then reports a known id as unknown.
    if [[ $'\n'"$known"$'\n' != *$'\n'"$id"$'\n'* ]]; then
      echo "Unknown adapter: $id" >&2
      echo "Known: $(printf '%s' "$known" | tr '\n' ' ')" >&2
      return 1
    fi
    if [[ "$item" == *:* ]]; then
      base="${item#*:}"
      row="$(grep "^$id|" <<<"$status")"
      bases="$(printf '%s' "$row" | cut -d'|' -f7)"
      if ! stillwater_base_valid "$bases" "$base"; then
        echo "Unknown base for $id: $base" >&2
        if [[ -n "$bases" ]]; then
          echo "Bases: $(stillwater_base_keys "$bases" | tr '\n' ' ')" >&2
        else
          echo "$id has no base themes." >&2
        fi
        return 1
      fi
    fi
  done
  return 0
}

check_ids() {
  local errs
  if ! errs="$(unknown_ids 2>&1)"; then
    # The message lists every app there is.
    STATUS_ALL=1 STATUS_LOADED=0 STATUS_DIR="" STATUS_SCRIPTS=()
    load_status quiet
    errs="$(unknown_ids 2>&1 || true)"
    stillwater_inline_end erase
    printf '%s\n' "$errs" >&2
    exit 1
  fi
}

# Prints the base asked for with id, and fails when id was not asked for.
wanted_base() {
  local id="$1" item
  for item in "${ONLY[@]}"; do
    if [[ "$item" == "$id" ]]; then
      return 0
    fi
    if [[ "$item" == "$id":* ]]; then
      printf '%s' "${item#*:}"
      return 0
    fi
  done
  return 1
}

prompt_interactive() {
  if [[ ! -t 0 || ! -t 1 ]]; then
    echo "install.sh needs a terminal, or pass --all or adapter ids." >&2
    exit 1
  fi
  stillwater_picker_init_style
  if ! stillwater_picker poll_status; then
    kill $(jobs -p) 2>/dev/null || true
    rm -rf "$STATUS_DIR"
    exit 0
  fi
  load_status quiet
  ONLY=("${STILLWATER_PICKED[@]+"${STILLWATER_PICKED[@]}"}")
}

if [[ "$LIST" == 1 ]]; then
  load_status
  check_ids
  print_list
  exit 0
fi

# Named installs and --all draw inline on the normal screen, so the progress you
# watch is the output that stays.
if [[ "$ALL" == 1 || ${#ONLY[@]} -gt 0 ]]; then
  if [[ ( "$ALL" == 1 || "$INTERACTIVE" != 1 ) && -t 1 && -t 2 ]]; then
    stillwater_picker_init_style
    stillwater_inline_begin
    load_status progress
  else
    load_status
  fi
fi
check_ids

FILTER=0
if [[ "$ALL" == 1 ]]; then
  ONLY=()
  FILTER=0
elif [[ ${#ONLY[@]} -gt 0 && "$INTERACTIVE" != 1 ]]; then
  FILTER=1
else
  prompt_interactive
  FILTER=1
  check_ids
fi

installed=0
skipped=0
failed=0
jobs_id=()
jobs_label=()
jobs_theme=()
jobs_kind=()
jobs_state=()
jobs_next=()
jobs_base=()
jobs_base_label=()

while IFS='|' read -r id label app theme _note _dest bases base; do
  pick=""
  if [[ "$FILTER" == 1 ]]; then
    if [[ ${#ONLY[@]} -eq 0 ]]; then
      continue
    fi
    if ! pick="$(wanted_base "$id")"; then
      continue
    fi
  fi
  if [[ -n "$pick" && "$pick" != "$base" ]]; then
    if [[ "$theme" != none ]]; then
      theme=switch
    fi
    base="$pick"
  fi
  base_label=""
  if [[ -n "$base" ]]; then
    base_label="$(stillwater_base_label "$bases" "$base" || true)"
  fi
  if [[ "$app" != found ]]; then
    skipped=$((skipped + 1))
    if [[ "$FILTER" == 1 ]]; then
      jobs_id+=("$id")
      jobs_label+=("$label")
      jobs_theme+=("$theme")
      jobs_kind+=("skip")
      jobs_state+=("skip")
      jobs_next+=("")
      jobs_base+=("$base")
      jobs_base_label+=("$base_label")
    fi
    continue
  fi
  jobs_id+=("$id")
  jobs_label+=("$label")
  jobs_theme+=("$theme")
  jobs_kind+=("install")
  jobs_state+=("pending")
  jobs_next+=("$(stillwater_next_step "$id")")
  jobs_base+=("$base")
  jobs_base_label+=("$base_label")
done < <(collect_status)

stillwater_picker_init_style
CLACK=0
if stillwater_clack; then
  CLACK=1
fi

job_summary() {
  if [[ "$failed" -gt 0 ]]; then
    printf 'Installed %s, skipped %s, failed %s.' "$installed" "$skipped" "$failed"
  else
    printf 'Installed %s, skipped %s.' "$installed" "$skipped"
  fi
}

load_jobs() {
  SW_JOB_LABELS=("${jobs_label[@]+"${jobs_label[@]}"}")
  SW_JOB_THEMES=("${jobs_theme[@]+"${jobs_theme[@]}"}")
  SW_JOB_STATES=("${jobs_state[@]+"${jobs_state[@]}"}")
  SW_JOB_NEXTS=("${jobs_next[@]+"${jobs_next[@]}"}")
  SW_JOB_BASES=("${jobs_base_label[@]+"${jobs_base_label[@]}"}")
}

paint_jobs() {
  load_jobs
  stillwater_jobs_draw "$(job_summary)"
}

repaint_jobs() {
  load_jobs
  stillwater_jobs_redraw "$(job_summary)"
}

# Starts one adapter install in the background.
start_install() {
  local i="$1"
  local script="${jobs_script[$i]}"
  jobs_state[$i]="busy"
  if [[ "$CLACK" == 1 ]]; then
    "$BASH_EXE" "$script" install "${jobs_id[$i]}" "${jobs_base[$i]}" >/dev/null 2>&1 &
  else
    "$BASH_EXE" "$script" install "${jobs_id[$i]}" "${jobs_base[$i]}" >/dev/null &
  fi
  jobs_pid[$i]=$!
  running=$((running + 1))
}

# One adapter script can own several ids that share files, such as VSCodium and
# Code - OSS in ~/.vscode-oss, so a script runs one install at a time.
script_busy() {
  local j
  for j in ${jobs_pid[@]+"${!jobs_pid[@]}"}; do
    if [[ "${jobs_script[$j]}" == "$1" ]]; then
      return 0
    fi
  done
  return 1
}

# Background installs ignore SIGINT, so a cancelled run stops them and the
# commands they started itself.
stop_tree() {
  local children="" child
  if stillwater_has_cmd pgrep; then
    children="$(pgrep -P "$1" 2>/dev/null || true)"
  fi
  kill "$1" 2>/dev/null || true
  for child in $children; do
    stop_tree "$child"
  done
}

stop_installs() {
  local pid
  for pid in ${jobs_pid[@]+"${jobs_pid[@]}"}; do
    stop_tree "$pid"
  done
  wait 2>/dev/null || true
  print_notes
}

# What the adapters had to say, such as where a copy of a config is.
print_notes() {
  local file
  for file in "$STILLWATER_NOTES"/note.*; do
    if [[ -f "$file" ]]; then cat "$file"; fi
  done | sort
  rm -rf "$STILLWATER_NOTES"
}

finish_install() {
  local i="$1"
  local rc="$2"
  local name
  if [[ "$rc" == 0 ]]; then
    jobs_state[$i]="ok"
    installed=$((installed + 1))
    if [[ "$CLACK" != 1 ]]; then
      name="${jobs_label[$i]}"
      if [[ -n "${jobs_base_label[$i]}" ]]; then
        name="$name on ${jobs_base_label[$i]}"
      fi
      if [[ "$STILLWATER_DRY_RUN" == 1 ]]; then
        echo "Would install $name."
      else
        echo "Installed $name."
      fi
    fi
  else
    jobs_state[$i]="fail"
    jobs_next[$i]=""
    failed=$((failed + 1))
    if [[ "$CLACK" != 1 ]]; then
      echo "Failed ${jobs_label[$i]}."
    fi
  fi
}

jobs_pid=()
jobs_script=()
STILLWATER_NOTES="$(mktemp -d)"
export STILLWATER_NOTES
if [[ "$CLACK" == 1 ]]; then
  SW_STTY="${SW_STTY:-$(stty -g 2>/dev/null || true)}"
  [[ "${SW_INLINE:-0}" == 1 ]] || stillwater_screen_enter
  trap 'stop_installs; stillwater_picker_restore; trap - EXIT INT TERM; exit 130' INT TERM
  trap 'stillwater_picker_restore' EXIT
  trap 'SW_RESIZED=1' WINCH
  paint_jobs
else
  trap 'stop_installs; trap - INT TERM; exit 130' INT TERM
fi

# Adapters write to their own app's folders, so they install side by side, as
# many at once as the machine has cores.
throttle="$(getconf _NPROCESSORS_ONLN 2>/dev/null || true)"
if ! [[ "$throttle" =~ ^[0-9]+$ ]] || [[ "$throttle" -lt 2 ]]; then
  throttle=2
fi
queue=()
for i in "${!jobs_id[@]}"; do
  if [[ "${jobs_kind[$i]}" != install ]]; then
    if [[ "$CLACK" != 1 ]]; then
      echo "Skipped ${jobs_label[$i]}. Not found."
    fi
    continue
  fi
  jobs_script[$i]="$(adapter_for_id "${jobs_id[$i]}" || true)"
  if [[ -z "${jobs_script[$i]}" ]]; then
    jobs_state[$i]="fail"
    jobs_next[$i]=""
    failed=$((failed + 1))
    if [[ "$CLACK" != 1 ]]; then
      echo "Skipped ${jobs_label[$i]}. No installer."
    fi
    continue
  fi
  queue+=("$i")
done
running=0
while [[ ${#queue[@]} -gt 0 || "$running" -gt 0 ]]; do
  waiting=()
  for i in ${queue[@]+"${queue[@]}"}; do
    if [[ "$running" -lt "$throttle" ]] && ! script_busy "${jobs_script[$i]}"; then
      start_install "$i"
    else
      waiting+=("$i")
    fi
  done
  queue=(${waiting[@]+"${waiting[@]}"})
  for i in ${jobs_pid[@]+"${!jobs_pid[@]}"}; do
    if kill -0 "${jobs_pid[$i]}" 2>/dev/null; then
      continue
    fi
    if wait "${jobs_pid[$i]}"; then rc=0; else rc=$?; fi
    unset 'jobs_pid[i]'
    running=$((running - 1))
    finish_install "$i" "$rc"
  done
  if [[ "$CLACK" == 1 ]]; then
    SW_SPIN_I=$((SW_SPIN_I + 1))
    repaint_jobs
  fi
  if [[ "$running" -gt 0 ]]; then
    sleep 0.07
  fi
done

next_any=0
for i in "${!jobs_id[@]}"; do
  if [[ "${jobs_state[$i]}" == ok && -n "${jobs_next[$i]}" ]]; then
    next_any=1
    break
  fi
done

summary="Installed ${installed}, skipped ${skipped}."
if [[ "$failed" -gt 0 ]]; then
  summary="Installed ${installed}, skipped ${skipped}, failed ${failed}."
fi
if [[ "$CLACK" == 1 && "${SW_INLINE:-0}" == 1 ]]; then
  # The last frame is the output, unless the list did not fit and was cut short.
  repaint_jobs
  if [[ "${SW_INLINE_COMPACT:-0}" == 1 ]]; then
    stillwater_inline_end erase
    stillwater_jobs_print "$(job_summary)"
  else
    stillwater_inline_end
  fi
  trap - EXIT INT TERM
elif [[ "$CLACK" == 1 ]]; then
  stillwater_picker_restore
  trap - EXIT INT TERM
  load_jobs
  stillwater_jobs_print "$(job_summary)"
else
  if [[ "$next_any" == 1 ]]; then
    echo "Do this next."
    for i in "${!jobs_id[@]}"; do
      if [[ "${jobs_state[$i]}" == ok && -n "${jobs_next[$i]}" ]]; then
        printf '  %-22s  %s\n' "${jobs_label[$i]}" "${jobs_next[$i]}"
      fi
    done
  fi
  echo "$summary"
fi
print_notes
[[ "$failed" == 0 ]]
