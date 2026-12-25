#!/usr/bin/env bash
# The base themes of the Discord theme.
# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

vencord="$TMP/$(app_dir Vencord)"
vesktop="$TMP/$(app_dir vesktop)"
mkdir -p "$vencord"
printf '%s\n' '{}' >"$vencord/settings.json"
mkdir -p "$vesktop"
printf '%s\n' '{}' >"$vesktop/settings.json"
vencord_theme="$vencord/themes/Stillwater.theme.css"
H='_{1,2}[A-Za-z0-9_-]{5,6}' # a Discord class hash, old (__5e434) or new (_SY_P2T), so npm run update-classes does not break these checks
out="$("$BASH_EXE" "$ROOT/install.sh" vencord:base)"
printf '%s\n' "$out" | grep -q 'Installed Vencord / Vesktop on Base.' || fail "should install Vencord on Base: $out"
grep -q '@base base' "$vencord_theme" || fail "Base should be installed"
list="$("$BASH_EXE" "$ROOT/install.sh" --list vencord)"
printf '%s\n' "$list" | grep -E -q 'Vencord / Vesktop[[:space:]]+found[[:space:]]+current[[:space:]]+base' || fail "installed Base should be current on base"
"$BASH_EXE" "$ROOT/install.sh" vencord >/dev/null
grep -q '@base base' "$vencord_theme" || fail "a bare reinstall should keep the installed base"
if grep -q '@import' "$vencord_theme"; then fail "Base should not load anything at runtime"; fi
if grep -q '@container' "$vencord_theme"; then fail "Base colors should not hide behind a container query"; fi
grep -Fq -- '--background-base-low: var(--bg-4)' "$vencord_theme" || fail "Base should map Discord's surfaces"
grep -Fq '.theme-midnight:not(.custom-user-profile-theme)' "$vencord_theme" || fail "Base should cover Discord's Onyx theme"
if grep -E -q ':\s*(lime|magenta)\s*;' "$vencord_theme"; then fail "Base should drop midnight's placeholder colors"; fi
"$BASH_EXE" "$ROOT/install.sh" vencord:midnight >/dev/null
grep -q 'RoundedDiscord, radius rules only' "$vencord_theme" || fail "Midnight should round its corners with RoundedDiscord"
if sed -n '/RoundedDiscord, radius rules only/,$p' "$vencord_theme" | grep -E -q '^[[:space:]]*(margin|padding|width|height)'; then fail "RoundedDiscord on Midnight should only round corners, not move panels"; fi
if sed -n '/RoundedDiscord, radius rules only/,$p' "$vencord_theme" | grep -E -q "\.(chat|sidebar|page)$H\b"; then fail "RoundedDiscord should leave Midnight's panels alone"; fi
grep -Fq -- '--radius: 16px' "$vencord_theme" || fail "Midnight should set RoundedDiscord's radius"
if grep -Eq "form$H > \.base$H" "$vencord_theme"; then fail "the typing row must stay absolute so it does not push the chat up"; fi
guild_hash=$(grep -oE "bannerVisible$H" "$vencord_theme" | head -n 1); guild_hash=${guild_hash#bannerVisible}
if sed -n '/RoundedDiscord, radius rules only/,$p' "$vencord_theme" | grep -E -q "^\.(header$guild_hash|sidebarListRounded$H),"; then fail "RoundedDiscord should leave the server header and channel list to Midnight"; fi
grep -Eq "\.bannerVisible$H \.header$H" "$vencord_theme" || fail "Midnight should match the banner header corners to the channel list"
for pair in "system24|system24/build/system24.css" "oldcord|milbits.github.io/oldcord/src/main.css" "surcord|surCord/src/source.css"; do
  key="${pair%%|*}"
  "$BASH_EXE" "$ROOT/install.sh" "vencord:$key" >/dev/null
  grep -q "@base $key" "$vencord_theme" || fail "$key should be installed"
  grep -q "${pair#*|}" "$vencord_theme" || fail "$key should load its theme"
  grep -qi '#5aa8b4' "$vencord_theme" || fail "$key should use the Stillwater accent"
  if [[ "$key" == system24 ]]; then
    grep -q SimplifiedPanelArea "$vencord_theme" || fail "system24 should hide panel buttons until hover"
  fi
done
list="$("$BASH_EXE" "$ROOT/install.sh" --list vencord)"
printf '%s\n' "$list" | grep -E -q 'Vencord / Vesktop[[:space:]]+found[[:space:]]+current[[:space:]]+surcord' || fail "installed surCord should be current"
"$BASH_EXE" "$ROOT/install.sh" vencord:base >/dev/null
if err="$("$BASH_EXE" "$ROOT/install.sh" vencord:bogus 2>&1)"; then fail "unknown base should fail"; fi
printf '%s\n' "$err" | grep -q 'Unknown base for vencord: bogus' || fail "unknown base should name the base"
printf '%s\n' "$err" | grep -q 'midnight' || fail "unknown base should list the bases"
grep -v '@base' "$ROOT/vencord/midnight/Stillwater.theme.css" >"$vencord_theme"
list="$("$BASH_EXE" "$ROOT/install.sh" --list vencord)"
printf '%s\n' "$list" | grep -E -q 'Vencord / Vesktop[[:space:]]+found[[:space:]]+update[[:space:]]+Modified[[:space:]]+midnight' || fail "an unstamped install is the old Midnight theme"
"$BASH_EXE" "$ROOT/install.sh" vencord >/dev/null
grep -q '@base midnight' "$vencord_theme" || fail "updating an unstamped install should stamp Midnight"
