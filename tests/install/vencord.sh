#!/usr/bin/env bash
# Which Discord clients count as installed, and what the Midnight theme holds.
# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

vencord="$TMP/$(app_dir Vencord)"
vesktop="$TMP/$(app_dir vesktop)"
equibop="$TMP/$(app_dir equibop)"
mkdir -p "$vesktop"
printf '%s\n' '{}' >"$vesktop/settings.json"
list="$("$BASH_EXE" "$ROOT/install.sh" --list vencord equicord)"
printf '%s\n' "$list" | grep -E -q 'Vesktop[[:space:]]+found[[:space:]]+none' || fail "Vesktop-only should label as Vesktop"
if printf '%s\n' "$list" | grep -q 'Vencord /'; then fail "Vencord should not appear unless Vencord itself is installed"; fi
mkdir -p "$equibop/themes"
list="$("$BASH_EXE" "$ROOT/install.sh" --list vencord equicord)"
if printf '%s\n' "$list" | grep -E -q 'Equibop[[:space:]]+found'; then fail "a leftover equibop themes dir is not Equibop"; fi
if printf '%s\n' "$list" | grep -E -q 'Equicord[[:space:]]+found'; then fail "a leftover equibop themes dir is not Equicord"; fi
rm -rf "$vesktop" "$equibop"
mkdir -p "$vencord"
printf '%s\n' '{}' >"$vencord/settings.json"
list="$("$BASH_EXE" "$ROOT/install.sh" --list vencord equicord)"
printf '%s\n' "$list" | grep -E -q 'Vencord[[:space:]]+found[[:space:]]+none' || fail "Vencord-only should label as Vencord"
if printf '%s\n' "$list" | grep -q 'Vencord / Vesktop'; then fail "Vesktop should not appear until it is installed"; fi
mkdir -p "$vesktop"
printf '%s\n' '{}' >"$vesktop/settings.json"
out="$("$BASH_EXE" "$ROOT/install.sh" vencord)"
printf '%s\n' "$out" | grep -q 'Installed Vencord' || fail "should install Vencord"
theme="$vesktop/themes/Stillwater.theme.css"
[[ -f "$theme" ]] || fail "Vencord theme missing"
grep -q "midnight-discord" "$theme" || fail "Vencord theme should be a midnight flavor"
grep -q "#5aa8b4" "$theme" || fail "Vencord theme should map Stillwater accent"
grep -q "Improved Spotify Controls" "$theme" || fail "Vencord theme should carry Akira Spotify panel snippet"
if grep -q "@import.*improvedSpotifyControls" "$theme"; then fail "Vencord theme should vendor Improved Spotify Controls, not @import it: its nameplate rule cost ~25 ms of style recalc per DOM change"; fi
# A [class^=]/[class*=] subject under a :has() is tested on every restyled element and lagged Discord. Name the element's own class.
for css in "$ROOT"/vencord/*/Stillwater.theme.css; do
  slow="$(tr '\n' ' ' <"$css" | grep -oE ':has\([^{}]*\)[^{};,]*[ >]\[class[*^$]?=[^]]*\][^{};, ]*[[:space:]]*\{' || true)"
  [[ -z "$slow" ]] || fail "${css#"$ROOT"/} has a [class^=] subject under :has(), which lags Discord; use the element's own class: $slow"
done
grep -q "IconConsistencySource" "$theme" || fail "Vencord theme should import plugin icon consistency"
grep -q "compact-server-shortcuts" "$theme" || fail "Vencord theme should import compact server shortcuts"
grep -q "SimplifiedPanelArea" "$theme" || fail "Vencord theme should import Simplified Panel Area"
if grep -q "ImageViewerTweaks" "$theme"; then fail "Vencord theme should not import Image Viewer Tweaks"; fi
grep -Fq -- "--ics-full-album-art: false" "$theme" || fail "Vencord theme should not force ISOUL's album-art square"
H='_{1,2}[A-Za-z0-9_-]{5,6}' # a Discord class hash, old (__5e434) or new (_SY_P2T), so npm run update-classes does not break these checks
grep -Eq "wrapper$H:not\(:has\(\.rtcConnectionStatus$H\)\)" "$theme" || fail "Vencord theme should hide the empty voice wrapper"
grep -Fq "overflow: visible !important" "$theme" || fail "Vencord theme should not clip Spotify hover controls"
grep -Fq "var(--radius-lg) var(--radius-lg) 0 0" "$theme" || fail "Vencord theme should match midnight panel corner radius"
grep -Fq ".vc-spotify-progress-time" "$theme" || fail "Vencord theme should keep Spotify duration visible"
grep -Fq 'content: none !important' "$theme" || fail "Vencord theme should not render a slash between Spotify times"
grep -Fq "#vc-spotify-album-title" "$theme" || fail "Vencord theme should hide Spotify album metadata"
grep -q "custom-channel-textarea-text-area-height" "$theme" || fail "Vencord theme should align the chat box with the user panel"
if grep -Fq '[class*="container_"]' "$theme"; then fail "Vencord theme should not use global container :has() selectors"; fi
list="$("$BASH_EXE" "$ROOT/install.sh" --list vencord equicord)"
row="$(printf '%s\n' "$list" | grep 'Vencord / Vesktop')"
printf '%s\n' "$row" | grep -E -q 'found[[:space:]]+current' || fail "installed Vencord should be current"
if printf '%s\n' "$row" | grep -E -q "found[[:space:]]+current[[:space:]]+$version_re"; then
  fail "current Vencord should not repeat the shared version"
fi
