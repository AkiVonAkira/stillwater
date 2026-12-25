#!/usr/bin/env bash
# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

if err="$("$BASH_EXE" "$ROOT/install.sh" cursor:dark 2>&1)"; then fail "a base on an app without bases should fail"; fi
printf '%s\n' "$err" | grep -q 'cursor has no base themes' || fail "should say cursor has no bases"

if err="$("$BASH_EXE" "$ROOT/install.sh" bogus 2>&1)"; then fail "an unknown app should fail"; fi
printf '%s\n' "$err" | grep -q 'Unknown adapter: bogus' || fail "an unknown app should be named: $err"
printf '%s\n' "$err" | grep -q 'Known: .*cursor.*zed' || fail "an unknown app should list every app: $err"
[[ "$("$BASH_EXE" "$ROOT/install.sh" --list cursor | grep -c ' skip ')" == 1 ]] || fail "--list cursor should show one row"
