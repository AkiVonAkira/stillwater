#!/usr/bin/env bash
source "$(dirname "$0")/../lib.sh"

file="$TMP/config"
printf '# Stillwater\nmy setting' >"$file"
ln "$file" "$TMP/original"
printf 'replacement' >"$TMP/new"
stillwater_write_back "$TMP/new" "$file"
printf '# Stillwater\nmy setting' | cmp -s - "$TMP/original" || fail "writing the config truncated its original inode"
cmp -s "$TMP/original" "$file.bak" || fail "a header is not proof of ownership"
printf 'later edit' >"$file"
printf 'replacement' >"$TMP/new"
stillwater_write_back "$TMP/new" "$file"
cmp -s "$TMP/original" "$file.bak" || fail "first backup was overwritten"
printf 'later edit' | cmp -s - "$file.bak.1" || fail "second edit was not saved"

printf 'theme = old\r\nkeep = "é"' >"$file"
stillwater_set_line "$file" theme 'theme = new'
printf 'theme = new\r\nkeep = "é"' | cmp -s - "$file" || fail "a line end changed"

ghost="$TMP/$(app_dir ghostty)"
kitty="$TMP/$(app_dir kitty)"
mkdir -p "$ghost" "$kitty"
printf 'config-file = ?user.conf\n' >"$ghost/config"
printf '# config-file = themes/Stillwater' >"$ghost/user.conf"
printf '# include themes/Stillwater.conf' >"$kitty/kitty.conf"
"$BASH_EXE" "$ROOT/install.sh" ghostty kitty >/dev/null
printf '# config-file = themes/Stillwater\nconfig-file = themes/Stillwater' | cmp -s - "$ghost/user.conf" || fail "commented Ghostty include"
printf '# include themes/Stillwater.conf\ninclude themes/Stillwater.conf' | cmp -s - "$kitty/kitty.conf" || fail "commented Kitty include"

settings="$TMP/$(app_dir Code)/User/settings.json"
mkdir -p "$(dirname "$settings")" "$TMP/.vscode/extensions"
for path in "$settings" "$TMP/.vscode/extensions/extensions.json"; do
  printf '["private"]' >"$path"
  chmod 200 "$path"
  if [[ ! -r "$path" ]]; then
    if out="$("$BASH_EXE" "$ROOT/install.sh" vscode 2>&1)"; then fail "unreadable $path was accepted"; fi
    [[ "$out" == *"$path"* ]] || fail "missing path in $out"
    [[ ! -e "$TMP/.vscode/extensions/kayzel.stillwater-theme-$version" ]] || fail "installed over an unreadable config"
  fi
  chmod 600 "$path"
  printf '["private"]' | cmp -s - "$path" || fail "lost unreadable config"
  rm "$path"
done

rex="$TMP/$(app_dir rex)"
mkdir -p "$rex"
printf '# dark_theme_color_palette = default\r\ndark_theme_color_palette = old\n[server]\r\nsetting = 1' >"$rex/config.ini"
"$BASH_EXE" "$ROOT/rex/install.sh" install rex >/dev/null
printf '# dark_theme_color_palette = default\r\ndark_theme_color_palette = stillwater\nuse_system_accent_color = false\r\n[server]\r\nsetting = 1' |
  cmp -s - "$rex/config.ini" || fail "Rex changed a comment or line ending"

printf 'complete config' >"$file"
printf 'replacement' >"$TMP/new"
if (mv() { return 1; }; stillwater_write_back "$TMP/new" "$file"); then fail "accepted a failed replacement"; fi
printf 'complete config' | cmp -s - "$file" || fail "a failed replacement damaged the original"

registry="$TMP/.cursor/extensions"
mkdir -p "$registry"
other='{ "identifier": { "id": "safe.extension" }, "metadata":{"a":{"b":{"c":{"d":{"e":{"f":{"g":{"h":"original"}}}}}}}} }'
printf '[\r\n  %s\r\n]' "$other" >"$registry/extensions.json"
"$BASH_EXE" "$ROOT/install.sh" cursor >/dev/null
grep -qF "$other" "$registry/extensions.json" || fail "changed another extension's metadata"
[[ "$(tail -c 1 "$registry/extensions.json")" == ']' ]] || fail "added a final registry newline"

printf 'theme = old\r\n' >"$file"
stillwater_set_line "$file" theme 'theme = C:\new\theme'
printf '%s\r\n' 'theme = C:\new\theme' | cmp -s - "$file" || fail "awk interpreted a backslash in a setting"
