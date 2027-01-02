# Installs every adapter into a home with a space in its path, over configs the user already wrote,
# twice. Fails when an install loses the user's settings, writes broken JSON, changes something the
# second time, or replaces a linked file.
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$Installer = Join-Path $Root "install.ps1"
$Tmp = Join-Path ([IO.Path]::GetTempPath()) ("stillwater-test-" + [guid]::NewGuid().ToString("N"))
$H = Join-Path $Tmp "my home"
New-Item -ItemType Directory -Path $H | Out-Null
$env:STILLWATER_HOME = $H
# A real app folder outside the home must stay untouched.
$env:T3CODE_HOME = Join-Path $Tmp "real t3"
# Apps on this machine's PATH would count as found.
$env:PATH = if ($IsWindows) { "$PSHOME;$env:SystemRoot\System32" } else { $PSHOME }
$version = (Get-Content -Raw (Join-Path $Root "palette.json") | ConvertFrom-Json).version

function Fail([string]$Message) {
  Write-Host "FAIL: $Message"
  exit 1
}

function Invoke-Installer([string]$Script) {
  $out = & pwsh -NoProfile -File $Script @args 2>&1 | Out-String
  return [pscustomobject]@{ Code = $LASTEXITCODE; Out = ($out -replace "`e\[[0-9;]*[A-Za-z]", "") }
}

function Put([string]$Path, [string]$Text) {
  $file = Join-Path $H $Path
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $file) | Out-Null
  [IO.File]::WriteAllText($file, $Text)
}

function Read-File([string]$Path) { [IO.File]::ReadAllText((Join-Path $H $Path)) }

function Assert-Has([string]$Path, [string]$Text) {
  $have = Read-File $Path
  if (-not $have.Contains($Text)) { Fail "$Path should contain: $Text`n$have" }
}

try {
  $r = Invoke-Installer $Installer -All
  if ($r.Code -ne 0) { Fail "-All in an empty home exited $($r.Code): $($r.Out)" }
  $wrote = @(Get-ChildItem -LiteralPath $H -Recurse -File -Force)
  if ($wrote) { Fail "an install with no apps wrote $wrote" }

  $roaming = "AppData/Roaming"
  $clients = if ($IsWindows) { $roaming } elseif ($IsMacOS) { "Library/Application Support" } else { ".config" }
  $spotifast = if ($IsWindows) { "$roaming/paolino/spotifast/config" } elseif ($IsMacOS) { "$clients/me.paolino.spotifast" } else { ".config/spotifast" }
  foreach ($dir in ".config/nvim", ".local/share/PrismLauncher", ".local/share/app.harbor", ".t3", ".config/spicetify", "AppData/Local/Microsoft/Windows Terminal", "vault one/.obsidian", "vault two/.obsidian") {
    New-Item -ItemType Directory -Force -Path (Join-Path $H $dir) | Out-Null
  }
  Put ".cursor/extensions/extensions.json" '[{"identifier":{"id":"a.first"}},{"identifier":{"id":"kayzel.stillwater-theme"},"version":"0.1.0"},{"identifier":{"id":"b.last"}}]'
  Put ".cursor/extensions/.obsolete" '{"a.old-1.0.0":true,"kayzel.stillwater-theme-0.1.0":true}'
  Put "$roaming/Cursor/User/settings.json" "// my { settings`n{`n  /* `"workbench.colorTheme`": `"no`" */`n  `"editor.fontSize`": 13,`n  `"[css]`": { `"workbench.colorTheme`": `"nested`" }, // keep`n}`n"
  Put "$roaming/Code/User/settings.json" '{ "a": "http://x/{y}", "workbench.colorTheme" : "Old", "b": [1, 2] }'
  Put "$roaming/VSCodium/User/settings.json" '{}'
  Put "$roaming/Windsurf/User/settings.json" ''
  Put "$roaming/Code - Insiders/User/settings.json" '{"workbench.colorTheme": "Stillwater"}'
  Put "vault one/.obsidian/appearance.json" '{}'
  Put "vault two/.obsidian/appearance.json" '{"baseFontSize":16}'
  $vaults = [ordered]@{ a = @{ path = "$H/vault one" }; b = @{ path = "$H/vault two" }; c = @{ path = "$H/gone" } }
  Put ".config/obsidian/obsidian.json" (@{ vaults = $vaults } | ConvertTo-Json -Depth 4)
  Put "$spotifast/settings.json" '{"volume": 37}'
  Put ".config/zed/settings.json" '{"terminal": {"theme": "mine"}, "theme": "Old", "vim_mode": true}'
  Put ".config/sublime-text/Packages/User/Preferences.sublime-settings" '{"color_scheme": "Old", "font_size": 11}'
  Put ".config/noctalia/config.toml" "[bar]`nenabled = true"
  Put ".config/kitty/kitty.conf" 'font_size 11'
  # Windows makes symbolic links only for an administrator or in developer mode.
  New-Item -ItemType Directory -Force -Path (Join-Path $H ".config/btop") | Out-Null
  $linked = $true
  Put "dotfiles/btop.conf" "color_theme = `"Default`"`nvim_keys = true`n"
  try {
    New-Item -ItemType SymbolicLink -Path (Join-Path $H ".config/btop/btop.conf") -Target (Join-Path $H "dotfiles/btop.conf") | Out-Null
  } catch {
    $linked = $false
    Write-Host "cannot create a symbolic link here, so the linked dotfile check did not run"
    Put ".config/btop/btop.conf" (Read-File "dotfiles/btop.conf")
  }
  Put ".config/ghostty/config" "font-size = 11`ntheme = Old`n"
  Put ".config/helix/config.toml" "[editor]`nmouse = false`n"
  Put ".config/fastfetch/config.jsonc" "{ `"mine`": 1 }`n"
  Put ".config/starship.toml" "add_newline = true`n"
  Put "Documents/PowerShell/Microsoft.PowerShell_profile.ps1" "Set-Alias ll ls`n"
  Put "AppData/Local/Superlogical/Rex/config.ini" "[server]`ntailscale_enabled = true`n"
  Put "$clients/Vencord/settings.json" '{}'
  Put "$clients/equicord/settings.json" '{}'

  $was = @{}
  foreach ($file in Get-ChildItem -LiteralPath $H -Recurse -File -Force) {
    if (-not $file.LinkType) { $was[$file.FullName] = [IO.File]::ReadAllText($file.FullName) }
  }
  $r = Invoke-Installer $Installer -All
  if ($r.Code -ne 0) { Fail "-All exited $($r.Code): $($r.Out)" }
  # Every config that changed has a copy of the original beside it, and no other file has one.
  foreach ($file in Get-ChildItem -LiteralPath $H -Recurse -File -Force) {
    $path = $file.FullName
    if ($path.EndsWith(".bak")) {
      if (-not $was.ContainsKey($path.Substring(0, $path.Length - 4))) { Fail "$path is a copy of a file the user did not have" }
      continue
    }
    if (-not $was.ContainsKey($path)) { continue }
    $changed = $was[$path] -cne [IO.File]::ReadAllText($path)
    $copy = Test-Path -LiteralPath "$path.bak"
    if ($copy -and -not $changed) { Fail "$path did not change, but has a copy" }
    if ($changed -and (-not $copy -or [IO.File]::ReadAllText("$path.bak") -cne $was[$path])) { Fail "$path changed without a copy of the original beside it" }
    if ($changed -and -not $r.Out.Replace("\", "/").Contains("$path.bak".Replace("\", "/"))) { Fail "the installer should print where the copy of $path is: $($r.Out)" }
  }
  if ($linked -and -not (Get-Item -LiteralPath (Join-Path $H ".config/btop/btop.conf") -Force).LinkType) { Fail "an install should not replace a linked dotfile" }
  # The registered extension carries its install time.
  $texts = @{}
  foreach ($file in Get-ChildItem -LiteralPath $H -Recurse -File -Force) {
    $texts[$file.FullName] = [IO.File]::ReadAllText($file.FullName) -replace '"installedTimestamp":\d+'
  }

  # Every folder with an install.ps1 has to be seeded above. Ryoku is Linux only and has no pwsh install.
  $list = (Invoke-Installer $Installer -List).Out
  if ($list -match '(?m)^.* found +(none|update) .*$') { Fail "should be current after an install: $($Matches[0])" }
  foreach ($dir in Get-ChildItem -LiteralPath $Root -Directory) {
    if (-not (Test-Path (Join-Path $dir.FullName "install.ps1")) -or $dir.Name -eq "ryoku") { continue }
    $id = if ($dir.Name -eq "vscode") { "cursor" } else { $dir.Name }
    if ($list -notmatch " found +current .* $id +") { Fail "$id is not installed. A new adapter needs its folder and a config above. $list" }
  }

  $r = Invoke-Installer $Installer -All
  if ($r.Code -ne 0) { Fail "a second -All exited $($r.Code): $($r.Out)" }
  if ($r.Out -match "Kept your config") { Fail "a second install should not copy anything: $($r.Out)" }
  foreach ($file in Get-ChildItem -LiteralPath $H -Recurse -File -Force) {
    $text = [IO.File]::ReadAllText($file.FullName) -replace '"installedTimestamp":\d+'
    if (-not $texts.ContainsKey($file.FullName) -or $texts[$file.FullName] -cne $text) { Fail "a second install changed $($file.FullName)" }
  }
  if (Test-Path -LiteralPath $env:T3CODE_HOME) { Fail "an install into STILLWATER_HOME wrote to T3CODE_HOME" }
  if (Test-Path -LiteralPath (Join-Path $H "gone")) { Fail "the Obsidian install created a vault that no longer exists" }

  $ids = @((Read-File ".cursor/extensions/extensions.json" | ConvertFrom-Json).identifier.id) -join " "
  if ($ids -ne "a.first b.last kayzel.stillwater-theme") { Fail "extensions.json should keep the other extensions: $ids" }
  if ((Read-File ".cursor/extensions/.obsolete").Trim() -ne '{"a.old-1.0.0":true}') { Fail ".obsolete should keep the other entries" }
  Assert-Has "$roaming/Cursor/User/settings.json" '/* "workbench.colorTheme": "no" */'
  Assert-Has "$roaming/Cursor/User/settings.json" '"[css]": { "workbench.colorTheme": "nested" }, // keep'
  Assert-Has "$roaming/Cursor/User/settings.json" "`n  `"workbench.colorTheme`": `"Stillwater`","
  if ((Read-File "$roaming/Code/User/settings.json") -cne '{ "a": "http://x/{y}", "workbench.colorTheme" : "Stillwater", "b": [1, 2] }') { Fail "VS Code settings: $(Read-File "$roaming/Code/User/settings.json")" }
  if ((Read-File ".config/zed/settings.json") -cne '{"terminal": {"theme": "mine"}, "theme": "Stillwater", "vim_mode": true}') { Fail "Zed settings: $(Read-File ".config/zed/settings.json")" }
  Assert-Has "vault two/.obsidian/appearance.json" '"baseFontSize":16'
  Assert-Has "$spotifast/settings.json" '"volume": 37'
  Assert-Has ".config/sublime-text/Packages/User/Preferences.sublime-settings" '"font_size": 11'
  if ((Read-File ".config/kitty/kitty.conf") -notmatch '(?m)^font_size 11\r?$[\s\S]*^include themes/Stillwater\.conf\r?$') { Fail "kitty.conf: $(Read-File ".config/kitty/kitty.conf")" }
  Assert-Has ".config/btop/btop.conf" 'color_theme = "stillwater"'
  Assert-Has ".config/btop/btop.conf" 'vim_keys = true'
  Assert-Has ".config/ghostty/config" 'font-size = 11'
  Assert-Has ".config/helix/config.toml" 'mouse = false'
  Assert-Has ".config/fastfetch/config.jsonc.bak" '"mine": 1'
  Assert-Has ".config/starship.toml.bak" 'add_newline = true'
  Assert-Has "Documents/PowerShell/Microsoft.PowerShell_profile.ps1.bak" 'Set-Alias ll ls'
  Assert-Has "AppData/Local/Superlogical/Rex/config.ini" 'tailscale_enabled = true'
  foreach ($file in "$roaming/VSCodium/User/settings.json", "$roaming/Windsurf/User/settings.json", "vault one/.obsidian/appearance.json", "vault two/.obsidian/appearance.json", "$spotifast/settings.json") {
    try { [Text.Json.JsonDocument]::Parse((Read-File $file)).Dispose() } catch { Fail "$file is not valid JSON: $(Read-File $file)" }
  }

  # A changed config that already has a copy keeps the first one.
  Put "$roaming/Code/User/settings.json" '{"workbench.colorTheme": "Third"}'
  $r = Invoke-Installer $Installer vscode
  if ($r.Code -ne 0) { Fail "reinstalling over a changed theme exited $($r.Code): $($r.Out)" }
  Assert-Has "$roaming/Code/User/settings.json" '"Stillwater"'
  Assert-Has "$roaming/Code/User/settings.json.bak" '"Old"'
  Assert-Has "$roaming/Code/User/settings.json.bak.1" '"Third"'

  # Invalid changes must never reach the live file.
  & {
    . (Join-Path $Root "install/lib.ps1")
    foreach ($bad in '{"a": 1', '{"a": 1,}') {
      Put "restore/settings.json" '{"a": 1}'
      $why = ""
      try { Set-StillwaterConfig (Join-Path $H "restore/settings.json") $bad -Json } catch { $why = [string]$_ }
      if ($why -notmatch "left it alone") { Fail "a rejected change to $bad should say so: $why" }
      if ((Read-File "restore/settings.json") -cne '{"a": 1}') { Fail "a change to $bad should be rejected" }
    }
  }

  # A config that is not an object is reported, not overwritten.
  foreach ($bad in 'oops', 'oops {"a": 1}', '{"a": 1', '{"workbench.colorTheme": }') {
    Put "$roaming/Code/User/settings.json" $bad
    $r = Invoke-Installer $Installer vscode
    if ($r.Code -eq 0) { Fail "settings of $bad should fail the install: $($r.Out)" }
    if ((Read-File "$roaming/Code/User/settings.json") -cne $bad) { Fail "settings of $bad should stay as they are" }
  }
  Put ".cursor/extensions/extensions.json" '{"oops": 1}'
  $r = Invoke-Installer $Installer cursor
  if ($r.Code -eq 0) { Fail "an extensions.json that is not a list should fail: $($r.Out)" }
  if ((Read-File ".cursor/extensions/extensions.json") -cne '{"oops": 1}') { Fail "an extensions.json that is not a list should stay as it is" }

  # A config with Windows line ends keeps them, in the lines the installer adds too.
  $crlf = [ordered]@{
    "$roaming/Code/User/settings.json" = "{`r`n  `"a`": 1`r`n}`r`n"
    ".cursor/extensions/.obsolete" = "{`r`n  `"a.old-1.0.0`": true,`r`n  `"kayzel.stillwater-theme-0.1.0`": true`r`n}`r`n"
    ".cursor/extensions/extensions.json" = "[`r`n  {`"identifier`":{`"id`":`"a.first`"}}`r`n]`r`n"
    ".config/kitty/kitty.conf" = "scrollback_lines 5`r`nfont_size 11"
    ".config/btop/btop.conf" = "color_theme = `"Default`"`r`nvim_keys = true`r`n"
    ".config/ghostty/config" = "config-file = ?user.conf`r`n"
    ".config/ghostty/user.conf" = "font-size = 11`r`ntitle = x"
    ".config/helix/config.toml" = "[editor]`r`nmouse = false`r`n"
    "AppData/Local/Superlogical/Rex/config.ini" = "[server]`r`ntailscale_enabled = true`r`n"
  }
  $H = Join-Path $Tmp "crlf"
  $env:STILLWATER_HOME = $H
  foreach ($path in $crlf.Keys) { Put $path $crlf[$path] }
  $r = Invoke-Installer $Installer -All
  if ($r.Code -ne 0) { Fail "-All over configs with Windows line ends exited $($r.Code): $($r.Out)" }
  foreach ($path in $crlf.Keys) {
    $text = Read-File $path
    if ($path -ne ".config/ghostty/config" -and $text -ceq $crlf[$path]) { Fail "$path should change" }
    if ($text -match '(?<!\r)\n') { Fail "$path had Windows line ends, and now mixes them: $($text | ConvertTo-Json)" }
  }

  # A theme folder linked to this checkout installs over itself without deleting it. A junction needs no admin rights.
  $repo = Join-Path $Tmp "repo"
  $env:STILLWATER_HOME = Join-Path $Tmp "linked"
  $ext = Join-Path $env:STILLWATER_HOME ".cursor/extensions"
  New-Item -ItemType Directory -Force -Path $repo, $ext | Out-Null
  foreach ($name in "vscode", "install", "install.ps1", "palette.json") { Copy-Item -Recurse -LiteralPath (Join-Path $Root $name) -Destination $repo }
  $type = if ($IsWindows) { "Junction" } else { "SymbolicLink" }
  New-Item -ItemType $type -Path (Join-Path $ext "kayzel.stillwater-theme-$version") -Target (Join-Path $repo "vscode") | Out-Null
  $r = Invoke-Installer (Join-Path $repo "install.ps1") cursor
  if ($r.Code -ne 0) { Fail "a linked extension should install: $($r.Out)" }
  if (-not (Test-Path (Join-Path $repo "vscode/themes/stillwater-color-theme.json"))) { Fail "installing over a link deleted the checkout's theme" }

  & (Join-Path $PSScriptRoot "config.ps1")
  Write-Host "ok"
} finally {
  Remove-Item -LiteralPath $Tmp -Recurse -Force -ErrorAction SilentlyContinue
}
exit 0
