#!/usr/bin/env bash
# bash tests/test_install.sh [part...]
# STILLWATER_TEST_JOBS sets how many parts run at once.
set -eu

DIR="$(cd "$(dirname "$0")" && pwd)"
BASH_EXE="${BASH:-bash}"
LOGS="$(mktemp -d)"
pids=()
trap 'kill ${pids[@]+"${pids[@]}"} 2>/dev/null || true; wait; rm -rf "$LOGS"' EXIT

names=("$@")
if [[ ${#names[@]} -eq 0 ]]; then
  # The longest parts start first.
  names=(adapters-plain vencord-bases adapters-refuse cursor vencord-update adapters-crlf adapters-tty adapters-refuse-tty adapters-files)
  for file in "$DIR"/install/*.sh; do
    name="$(basename "$file" .sh)"
    if [[ " ${names[*]} " != *" $name "* ]]; then names+=("$name"); fi
  done
fi

max="${STILLWATER_TEST_JOBS:-6}"
failed=0
next=0
while [[ "$next" -lt ${#names[@]} || ${#pids[@]} -gt 0 ]]; do
  while [[ "$next" -lt ${#names[@]} && ${#pids[@]} -lt "$max" ]]; do
    name="${names[$next]}"
    if [[ "$name" == adapters-* ]]; then
      "$BASH_EXE" "$DIR/test_adapters.sh" "${name#adapters-}" >"$LOGS/$next" 2>&1 </dev/null &
    else
      "$BASH_EXE" "$DIR/install/$name.sh" >"$LOGS/$next" 2>&1 </dev/null &
    fi
    pids[$next]=$!
    next=$((next + 1))
  done
  for i in "${!pids[@]}"; do
    if kill -0 "${pids[$i]}" 2>/dev/null; then continue; fi
    if wait "${pids[$i]}"; then
      echo "ok    ${names[$i]} (at ${SECONDS}s)"
    else
      echo "FAIL  ${names[$i]} (at ${SECONDS}s)"
      failed=1
    fi
    cat "$LOGS/$i"
    unset 'pids[i]'
  done
  sleep 0.2
done
[[ "$failed" == 0 ]] || exit 1
echo "ok"
