$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "../install/lib.ps1")
if ((Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot "../install/lib.ps1")) -match "ResolveLinkTarget|Text\.Json\.JsonDocument|\[IO.File\]::Move\([^)]*,[^)]*,") { throw "Config writes must use .NET Framework 4.8 APIs" }
$dir = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $dir | Out-Null
try {
  if (Get-StillwaterJsonKind '{"a":tru/*comment*/e}') { throw "A comment cannot join parts of a JSON value" }
  $file = Join-Path $dir "config"
  $original = "# Stillwater`nmy setting"
  [IO.File]::WriteAllText($file, $original)
  New-Item -ItemType HardLink -Path "$file.original" -Target $file | Out-Null
  Set-StillwaterConfig $file "replacement"
  if ([IO.File]::ReadAllText("$file.original") -cne $original) { throw "writing the config truncated its original inode" }
  if ([IO.File]::ReadAllText("$file.bak") -cne $original) { throw "a header is not proof of ownership" }
  [IO.File]::WriteAllText($file, "later edit")
  Set-StillwaterConfig $file "replacement"
  if ([IO.File]::ReadAllText("$file.bak") -cne $original -or [IO.File]::ReadAllText("$file.bak.1") -cne "later edit") { throw "lost an earlier edit" }

  $locked = [IO.File]::Open($file, "Open", "ReadWrite", "None")
  try {
    $why = ""
    try { Set-StillwaterJson $file theme '"new"' } catch { $why = [string]$_ }
    if (-not $why.Contains($file)) { throw "missing read error for $file" }
  } finally { $locked.Dispose() }
  if ([IO.File]::ReadAllText($file) -cne "replacement") { throw "lost unreadable config" }

  $env:STILLWATER_HOME = $dir

  $registry = Join-Path $dir ".cursor/extensions"
  New-Item -ItemType Directory -Path $registry -Force | Out-Null
  $other = '{ "identifier": { "id": "safe.extension" }, "metadata":{"a":{"b":{"c":{"d":{"e":{"f":{"g":{"h":"original"}}}}}}}} }'
  $json = Join-Path $registry "extensions.json"
  [IO.File]::WriteAllText($json, "[`r`n  $other`r`n]")
  & (Join-Path $PSScriptRoot "../vscode/install.ps1") -Action install -Only cursor | Out-Null
  $registryText = [IO.File]::ReadAllText($json)
  if (-not $registryText.Contains($other) -or -not $registryText.EndsWith("]")) { throw "changed another extension or the last line end" }
  $kitty = Join-Path $dir ".config/kitty"
  New-Item -ItemType Directory -Path $kitty | Out-Null
  $conf = Join-Path $kitty "kitty.conf"
  [IO.File]::WriteAllText($conf, "# include themes/Stillwater.conf")
  & (Join-Path $PSScriptRoot "../kitty/install.ps1") -Action install -Only kitty | Out-Null
  if ([IO.File]::ReadAllText($conf) -cne "# include themes/Stillwater.conf`ninclude themes/Stillwater.conf") { throw "commented Kitty include" }

  $rex = Join-Path $dir "AppData/Local/Superlogical/Rex"
  New-Item -ItemType Directory -Path $rex -Force | Out-Null
  $ini = Join-Path $rex "config.ini"
  [IO.File]::WriteAllText($ini, "# dark_theme_color_palette = default`r`ndark_theme_color_palette = old`n[server]`r`nsetting = 1")
  & (Join-Path $PSScriptRoot "../rex/install.ps1") -Action install -Only rex | Out-Null
  if ([IO.File]::ReadAllText($ini) -cne "# dark_theme_color_palette = default`r`ndark_theme_color_palette = stillwater`nuse_system_accent_color = false`r`n[server]`r`nsetting = 1") {
    throw "Rex changed a comment or line ending"
  }

  $spice = Join-Path $dir "config-xpui.ini"
  [IO.File]::WriteAllText($spice, "current_theme = stillwater`ninject_css = 0`n")
  function spicetify {
    if ($args[0] -eq "-c") { return $spice }
    if ($args[0] -contains "inject_css") { [IO.File]::WriteAllText($spice, "current_theme = stillwater`ncolor_scheme = stillwater`ninject_css = 1`nreplace_colors = 1`noverwrite_assets = 1`ninject_theme_js = 1`n") }
  }
  & (Join-Path $PSScriptRoot "../spicetify/install.ps1") -Action install -Only spicetify | Out-Null
  if ([IO.File]::ReadAllText("$spice.bak") -notmatch 'inject_css = 0' -or [IO.File]::ReadAllText($spice) -notmatch 'inject_css = 1') {
    throw "Spicetify should back up its config before changing the CSS setting"
  }
  & (Join-Path $PSScriptRoot "../spicetify/install.ps1") -Action install -Only spicetify | Out-Null
  if (Test-Path -LiteralPath "$spice.bak.1") { throw "unchanged Spicetify install made another backup" }
} finally {
  Remove-Item -LiteralPath $dir -Recurse -Force
}
