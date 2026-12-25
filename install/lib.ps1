# Shared helpers for Stillwater install scripts. Dotted from install.ps1 and */install.ps1.

if (-not $env:STILLWATER_ROOT) { $env:STILLWATER_ROOT = Split-Path -Parent $PSScriptRoot }

function Get-StillwaterPlatform {
  if ($env:OS -match "Windows") { return "windows" }
  switch ([System.Environment]::OSVersion.Platform) {
    "Win32NT" { return "windows" }
    "Unix" {
      if ($IsMacOS) { return "darwin" }
      return "linux"
    }
    default { return "windows" }
  }
}

function Get-StillwaterOsLabel {
  if ($null -ne $script:StillwaterOsLabel -and $script:StillwaterOsLabel -ne "") {
    return $script:StillwaterOsLabel
  }
  $script:StillwaterOsLabel = switch (Get-StillwaterPlatform) {
    "darwin" { "macos" }
    "windows" { "windows" }
    default {
      $release = "/etc/os-release"
      if (Test-Path $release) {
        $id = (Select-String -Path $release -Pattern '^ID=(.*)$').Matches.Groups[1].Value.Trim('"')
        if ($id) { "linux/$id" } else { "linux" }
      } else {
        "linux"
      }
    }
  }
  return $script:StillwaterOsLabel
}

function Initialize-StillwaterPaths {
  if ($env:STILLWATER_HOME) {
    $env:HOME = $env:STILLWATER_HOME
    $env:USERPROFILE = $env:STILLWATER_HOME
    $env:XDG_CONFIG_HOME = Join-Path $env:STILLWATER_HOME ".config"
    $env:XDG_DATA_HOME = Join-Path $env:STILLWATER_HOME ".local/share"
    $env:APPDATA = Join-Path $env:STILLWATER_HOME "AppData/Roaming"
    $env:LOCALAPPDATA = Join-Path $env:STILLWATER_HOME "AppData/Local"
    # These name the real app's folders, outside the throwaway home.
    Remove-Item Env:T3CODE_HOME, Env:SPICETIFY_CONFIG -ErrorAction SilentlyContinue
  }
  if (-not $env:HOME) { $env:HOME = $env:USERPROFILE }
  if (-not $env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME = Join-Path $env:HOME ".config" }
  if (-not $env:XDG_DATA_HOME) { $env:XDG_DATA_HOME = Join-Path $env:HOME ".local/share" }
  if (-not $env:APPDATA) { $env:APPDATA = Join-Path $env:HOME "AppData/Roaming" }
  if (-not $env:LOCALAPPDATA) { $env:LOCALAPPDATA = Join-Path $env:HOME "AppData/Local" }
}

# The Documents folder PowerShell loads its profile from. OneDrive and the folder's own settings can
# move it away from the home, and Windows knows where it is.
function Get-StillwaterDocuments {
  $dir = if (-not $env:STILLWATER_HOME) { [Environment]::GetFolderPath("MyDocuments", "DoNotVerify") }
  if ($dir) { return $dir }
  return (Join-Path $env:HOME "Documents")
}

# The line end a config uses, for the lines we add to it.
function Get-StillwaterEol([string]$Text) {
  if ($Text.Contains("`r`n")) { return "`r`n" }
  return "`n"
}

function Test-StillwaterCommand([string]$Name) {
  return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Test-StillwaterAnyCommand([string[]]$Names) {
  foreach ($name in $Names) {
    if (Test-StillwaterCommand $name) { return $true }
  }
  return $false
}

function Test-StillwaterAnyDir([string[]]$Dirs) {
  foreach ($dir in $Dirs) {
    if ($dir -and (Test-Path -LiteralPath $dir -PathType Container)) { return $true }
  }
  return $false
}

# True when Dest is a link into this checkout, which already holds the files.
function Test-StillwaterSamePath([string]$Src, [string]$Dest) {
  if (-not (Test-Path -LiteralPath $Dest)) { return $false }
  $real = foreach ($path in $Src, $Dest) {
    $full = [System.IO.Path]::GetFullPath($path)
    $at = [System.IO.Path]::GetPathRoot($full)
    foreach ($part in $full.Substring($at.Length).Split([char[]]"\/", [StringSplitOptions]::RemoveEmptyEntries)) {
      $at = Join-Path $at $part
      $link = (Get-Item -LiteralPath $at -Force).ResolveLinkTarget($true)
      if ($link) { $at = $link.FullName }
    }
    $at
  }
  return $real[0] -eq $real[1]
}

function Copy-StillwaterTree([string]$Src, [string]$Dest) {
  if ($env:STILLWATER_DRY_RUN -eq "1" -or (Test-StillwaterSamePath $Src $Dest)) { return }
  $parent = Split-Path -Parent $Dest
  New-Item -ItemType Directory -Force -Path $parent | Out-Null
  if (Test-Path -LiteralPath $Dest) { Remove-Item -LiteralPath $Dest -Recurse -Force }
  Copy-Item -Recurse -Force -LiteralPath $Src -Destination $Dest
}

function Copy-StillwaterFile([string]$Src, [string]$Dest) {
  if ($env:STILLWATER_DRY_RUN -eq "1" -or (Test-StillwaterSamePath $Src $Dest)) { return }
  $parent = Split-Path -Parent $Dest
  New-Item -ItemType Directory -Force -Path $parent | Out-Null
  Copy-Item -Force -LiteralPath $Src -Destination $Dest
}

# Tells the user something at the end of the run. install.ps1 hides what adapters print.
function Write-StillwaterNote([string]$Text) {
  if ($env:STILLWATER_NOTES -and (Test-Path -LiteralPath $env:STILLWATER_NOTES -PathType Container)) {
    [System.IO.File]::WriteAllText((Join-Path $env:STILLWATER_NOTES ([guid]::NewGuid().ToString("N"))), $Text)
  } else {
    [Console]::Error.WriteLine($Text)
  }
}

# Keeps the user's own config as FILE.bak, beside the file a link points to. The first copy stays,
# and a file that Stillwater wrote whole, which opens with its header, is never copied.
function Backup-StillwaterFile([string]$File) {
  $link = (Get-Item -LiteralPath $File -Force).ResolveLinkTarget($true)
  if ($link) { $File = $link.FullName }
  if (Get-Item -LiteralPath "$File.bak" -Force -ErrorAction Ignore) { return }
  $text = [System.IO.File]::ReadAllText($File)
  if (-not $text -or $text -cmatch '^(#|//) Stillwater') { return }
  [System.IO.File]::Copy($File, "$File.bak")
  Write-StillwaterNote "Kept your config as $File.bak"
}

# Prints json, jsonc (comments or trailing commas), or nothing when the text does not parse.
function Get-StillwaterJsonKind([string]$Text) {
  foreach ($kind in "json", "jsonc") {
    $options = [System.Text.Json.JsonDocumentOptions]::new()
    if ($kind -eq "jsonc") {
      $options.CommentHandling = [System.Text.Json.JsonCommentHandling]::Skip
      $options.AllowTrailingCommas = $true
    }
    try {
      [System.Text.Json.JsonDocument]::Parse($Text, $options).Dispose()
      return $kind
    } catch { }
  }
  return ""
}

# The one way to change a config the user already has. Copies it first, and writes only a change.
# With -Json it parses the file before and after, and puts it back when the change broke it. Strict
# JSON has to stay strict, because apps such as Obsidian do not read comments.
function Set-StillwaterConfig([string]$File, [string]$Text, [switch]$Json) {
  if ($env:STILLWATER_DRY_RUN -eq "1") { return }
  if (-not (Test-Path -LiteralPath $File -PathType Leaf)) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $File) | Out-Null
    [System.IO.File]::WriteAllText($File, $Text)
    return
  }
  $was = [System.IO.File]::ReadAllText($File)
  if ($was -ceq $Text) { return }
  $before = if ($Json -and $was.Trim()) { Get-StillwaterJsonKind $was }
  if ($Json -and $was.Trim() -and -not $before) { throw "$File is not valid JSON, so Stillwater left it alone." }
  $bytes = [System.IO.File]::ReadAllBytes($File)
  Backup-StillwaterFile $File
  [System.IO.File]::WriteAllText($File, $Text)
  if ($Json) {
    $after = Get-StillwaterJsonKind ([System.IO.File]::ReadAllText($File))
    if (-not $after -or ($before -eq "json" -and $after -ne "json")) {
      [System.IO.File]::WriteAllBytes($File, $bytes)
      throw "$File did not parse after the change, so Stillwater put your version back."
    }
  }
}

# Replaces a whole config with ours.
function Copy-StillwaterConfig([string]$Src, [string]$Dest) {
  if ($env:STILLWATER_DRY_RUN -eq "1" -or (Test-StillwaterSamePath $Src $Dest)) { return }
  if (Test-Path -LiteralPath $Dest -PathType Leaf) {
    Set-StillwaterConfig $Dest ([System.IO.File]::ReadAllText($Src))
  } else {
    Copy-StillwaterFile $Src $Dest
  }
}

# Sets a top-level key in a JSON or JSONC file and leaves every other byte alone. Value is JSON.
# With -Replace, a file without the key stays as it is. An object or array value is never replaced.
function Set-StillwaterJson([string]$File, [string]$Key, [string]$Value, [switch]$Replace) {
  if ($env:STILLWATER_DRY_RUN -eq "1") { return }
  $raw = if (Test-Path -LiteralPath $File -PathType Leaf) { [System.IO.File]::ReadAllText($File) } else { "" }
  if (-not $raw.Trim()) {
    if ($Replace) { return }
    Set-StillwaterConfig $File "{`n  `"$Key`": $Value`n}`n" -Json
    return
  }
  $tokens = @([regex]::Matches($raw, '//[^\n]*|/\*[\s\S]*?\*/|"(?:\\.|[^"\\])*"|[{}\[\]:,]|[^\s{}\[\]:,"/]+') |
    Where-Object { -not $_.Value.StartsWith("//") -and -not $_.Value.StartsWith("/*") })
  if (-not $tokens -or $tokens[0].Value -ne "{") { throw "$File is not a JSON object, so Stillwater left it alone." }
  $depth = 0
  $new = $null
  for ($i = 0; $i -lt $tokens.Count; $i++) {
    $text = $tokens[$i].Value
    if ($text -in "{", "[") { $depth++; continue }
    if ($text -in "}", "]") { $depth--; continue }
    if ($depth -ne 1 -or $text -cne "`"$Key`"" -or $i + 2 -ge $tokens.Count -or $tokens[$i + 1].Value -ne ":") { continue }
    $old = $tokens[$i + 2]
    if ($old.Value -in "{", "[") { return }
    if ($old.Value -in "}", ",") { throw "$File has no value for $Key, so Stillwater left it alone." }
    $new = $raw.Substring(0, $old.Index) + $Value + $raw.Substring($old.Index + $old.Length)
    break
  }
  if ($null -eq $new) {
    if ($depth -ne 0) { throw "$File is cut short, so Stillwater left it alone." }
    if ($Replace) { return }
    $at = $tokens[0].Index + 1
    $eol = Get-StillwaterEol $raw
    $rest = $raw.Substring($at)
    $tail = if ($tokens[1].Value -ne "}") { "," } elseif ($rest -match '^[ \t]*\}') { $eol } else { "" }
    $new = $raw.Substring(0, $at) + "$eol  `"$Key`": $Value$tail" + $rest
  }
  Set-StillwaterConfig $File $new -Json
}

function Get-StillwaterPalette {
  if (-not $script:StillwaterPalette) {
    $file = Join-Path $env:STILLWATER_ROOT "palette.json"
    $script:StillwaterPalette = (Get-Content -Raw -LiteralPath $file | ConvertFrom-Json).palette
  }
  return $script:StillwaterPalette
}

function Get-StillwaterVersion {
  if ($null -ne $script:StillwaterVersion -and $script:StillwaterVersion -ne "") {
    return $script:StillwaterVersion
  }
  $file = Join-Path $env:STILLWATER_ROOT "palette.json"
  $spec = Get-Content -Raw -LiteralPath $file | ConvertFrom-Json
  $script:StillwaterVersion = [string]$spec.version
  return $script:StillwaterVersion
}

function ConvertTo-StillwaterFg([string]$Hex) {
  $h = $Hex.TrimStart("#")
  if ($h.Length -ne 6) { return "" }
  $r = [Convert]::ToInt32($h.Substring(0, 2), 16)
  $g = [Convert]::ToInt32($h.Substring(2, 2), 16)
  $b = [Convert]::ToInt32($h.Substring(4, 2), 16)
  return "`e[38;2;${r};${g};${b}m"
}

function Get-StillwaterThemeAnsi {
  $p = Get-StillwaterPalette
  if ($env:NO_COLOR) {
    return @{
      Reset = ""; Accent = ""; AccentHover = ""; AccentDeep = ""
      Text = ""; Muted = ""; Warm = ""; Warn = ""; Error = ""; Clear = ""
    }
  }
  return @{
    Reset = "`e[0m"
    Accent = ConvertTo-StillwaterFg $p.accent
    AccentHover = ConvertTo-StillwaterFg $p.accentHover
    AccentDeep = ConvertTo-StillwaterFg $p.accentDeep
    Text = ConvertTo-StillwaterFg $p.text
    Muted = ConvertTo-StillwaterFg $p.textMuted
    Warm = ConvertTo-StillwaterFg $p.warm
    Warn = ConvertTo-StillwaterFg $p.warning
    Error = ConvertTo-StillwaterFg $p.error
    Clear = "`e[2K"
  }
}

function Get-StillwaterVsCodeExtId {
  return ("kayzel.stillwater-theme-{0}" -f (Get-StillwaterVersion))
}

function ConvertTo-StillwaterVsCodePath([string]$Path) {
  $norm = $Path.Replace("\", "/")
  if ($norm -match '^([A-Za-z]):/(.*)$') {
    return ("/{0}:/{1}" -f $Matches[1].ToLowerInvariant(), $Matches[2])
  }
  return $norm
}

function Remove-StillwaterOldVsCodeExtensions([string]$Parent, [string]$Keep) {
  if ($env:STILLWATER_DRY_RUN -eq "1") { return }
  if (-not (Test-Path -LiteralPath $Parent -PathType Container)) { return }
  Get-ChildItem -LiteralPath $Parent -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -like "kayzel.stillwater-theme-*" -and $_.Name -ne $Keep } |
    ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force }
}

function Register-StillwaterVsCodeExtension([string]$Dest) {
  $version = Get-StillwaterVersion
  $id = "kayzel.stillwater-theme"
  $root = Split-Path -Parent $Dest
  $folder = Split-Path -Leaf $Dest
  $jsonPath = Join-Path $root "extensions.json"
  $obsoletePath = Join-Path $root ".obsolete"
  if ($env:STILLWATER_DRY_RUN -eq "1") { return }
  New-Item -ItemType Directory -Force -Path $root | Out-Null
  if (Test-Path -LiteralPath $obsoletePath) {
    $obsoleteRaw = [string](Get-Content -Raw -LiteralPath $obsoletePath)
    $obsolete = $obsoleteRaw | ConvertFrom-Json
    $map = @{}
    $obsolete.PSObject.Properties | ForEach-Object {
      if ($_.Name -notlike "kayzel.stillwater-theme*") { $map[$_.Name] = $_.Value }
    }
    $obsoleteJson = if ($map.Count -eq 0) { "{}" } else { $map | ConvertTo-Json -Compress }
    if ($map.Count -lt @($obsolete.PSObject.Properties).Count) { Set-StillwaterConfig $obsoletePath ($obsoleteJson + (Get-StillwaterEol $obsoleteRaw)) -Json }
  }
  $list = @()
  $raw = ""
  if (Test-Path -LiteralPath $jsonPath) {
    $raw = [string](Get-Content -Raw -LiteralPath $jsonPath)
    if ($raw.Trim() -and -not $raw.TrimStart().StartsWith("[")) { throw "$jsonPath is not a JSON list, so Stillwater left it alone." }
    $parsed = $raw | ConvertFrom-Json
    if ($parsed) { $list = @($parsed) }
  }
  $path = ConvertTo-StillwaterVsCodePath ((Resolve-Path -LiteralPath $Dest).Path)
  # Already registered. Only the install time would change.
  $mine = @($list | Where-Object { $_.identifier.id -eq $id })
  if ($mine.Count -eq 1 -and $mine[0].version -eq $version -and $mine[0].location.path -eq $path) { return }
  $list = @($list | Where-Object { $_.identifier.id -ne $id })
  $entry = [pscustomobject]@{
    identifier = [pscustomobject]@{ id = $id }
    version = $version
    location = [pscustomobject]@{
      '$mid' = 1
      path = $path
      scheme = "file"
    }
    relativeLocation = $folder
    metadata = [pscustomobject]@{
      installedTimestamp = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
      pinned = $true
      source = "vsix"
      isPreReleaseVersion = $false
      hasPreReleaseVersion = $false
    }
  }
  $list += $entry
  $payload = @($list)
  $text = ConvertTo-Json -Depth 8 -Compress $payload
  if ($payload.Count -eq 1 -and $text -notmatch '^\s*\[') {
    $text = "[$text]"
  }
  Set-StillwaterConfig $jsonPath ($text + (Get-StillwaterEol $raw)) -Json
}

function Invoke-StillwaterCmd([string[]]$Cmd) {
  if ($env:STILLWATER_DRY_RUN -eq "1") { return $true }
  try {
    $global:LASTEXITCODE = 0
    & $Cmd[0] @($Cmd | Select-Object -Skip 1) *> $null
    return ($LASTEXITCODE -eq 0)
  } catch {
    return $false
  }
}

function Test-StillwaterIdWanted([string]$Id, [string[]]$Only) {
  if (-not $Only -or $Only.Count -eq 0) { return $true }
  return $Only -contains $Id
}

# Status rows are id|label|app|theme|note|dest|bases|base. Bases is
# "key=Label,key=Label" and base is the installed or default key; theme is the
# state of that base.
function Write-StillwaterStatus([string]$Id, [string]$Label, [string]$App, [string]$Theme, [string]$Note = "", [string]$Dest = "", [string]$Bases = "", [string]$Base = "") {
  Write-Output ("{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}" -f $Id, $Label, $App, $Theme, $Note, $Dest, $Bases, $Base)
}

function Get-StillwaterBaseList([string]$Spec) {
  $list = @()
  if (-not $Spec) { return $list }
  foreach ($part in $Spec.Split(",")) {
    if (-not $part) { continue }
    $eq = $part.IndexOf("=")
    if ($eq -lt 0) { $list += [pscustomobject]@{ Key = $part; Label = $part }; continue }
    $list += [pscustomobject]@{ Key = $part.Substring(0, $eq); Label = $part.Substring($eq + 1) }
  }
  return $list
}

function Test-StillwaterBaseValid([string]$Spec, [string]$Key) {
  if (-not $Key) { return $false }
  return @(Get-StillwaterBaseList $Spec | Where-Object { $_.Key -eq $Key }).Count -gt 0
}

function Get-StillwaterBaseLabel([string]$Spec, [string]$Key) {
  $hit = @(Get-StillwaterBaseList $Spec | Where-Object { $_.Key -eq $Key })
  if ($hit.Count -gt 0) { return $hit[0].Label }
  return ""
}

# Reads the "@base key" stamp an adapter writes into its installed file.
function Get-StillwaterPeekBase([string]$File) {
  if (-not $File -or -not (Test-Path -LiteralPath $File -PathType Leaf)) { return "" }
  $m = [regex]::Match((Get-Content -Raw -LiteralPath $File), '@base\s+([a-z0-9-]+)')
  if ($m.Success) { return $m.Groups[1].Value }
  return ""
}

function Get-StillwaterDisplayPath([string]$Path) {
  if (-not $Path) { return "" }
  $normalized = $Path.Replace("/", "\").TrimEnd("\")
  $leaf = Split-Path -Leaf $normalized
  if ($leaf -like "*.*") {
    $normalized = Split-Path -Parent $normalized
  }
  $homeDir = $env:HOME
  if (-not $homeDir) { $homeDir = $env:USERPROFILE }
  if ($homeDir) {
    $homeSlash = $homeDir.Replace("/", "\").TrimEnd("\")
    if ($normalized.StartsWith($homeSlash, [StringComparison]::OrdinalIgnoreCase)) {
      return ("~" + $normalized.Substring($homeSlash.Length)).Replace("\", "/")
    }
  }
  return $normalized.Replace("\", "/")
}

function Get-StillwaterTermSize {
  $cols = 80
  $lines = 24
  try {
    $w = [Console]::WindowWidth
    $h = [Console]::WindowHeight
    if ($w -ge 20) { $cols = $w }
    if ($h -ge 6) { $lines = $h }
  } catch { }
  return [pscustomobject]@{ Cols = $cols; Lines = $lines }
}

function Get-StillwaterTermCols {
  return (Get-StillwaterTermSize).Cols
}

function Get-StillwaterFitLeft([string]$Text, [int]$Max) {
  if (-not $Text -or $Max -le 0) { return "" }
  if ($Text.Length -le $Max) { return $Text }
  if ($Max -le 1) { return "…" }
  return "…" + $Text.Substring($Text.Length - $Max + 1)
}

function Get-StillwaterNextStep([string]$Id) {
  switch ($Id) {
    { $_ -in @("cursor", "vscode", "vscode-insiders", "vscodium", "code-oss", "windsurf") } {
      return "Set Color Theme to Stillwater."
    }
    "zed" { return "Set the theme to Stillwater." }
    "helix" { return "Set theme to stillwater in config.toml." }
    "neovim" { return "Run :colorscheme stillwater." }
    "sublime" { return "Set Color Scheme to Stillwater." }
    "vencord" { return "Enable Stillwater in Vencord themes." }
    "equicord" { return "Enable Stillwater in Equicord themes." }
    "t3" { return "Select Stillwater in T3 Code." }
    "spicetify" { return "Restart Spotify." }
    "spotifast" { return "Select Stillwater under Settings, Appearance, Theme." }
    "ryoku" { return "Select Stillwater in Ryoku." }
    "obsidian" { return "Set the Appearance theme to Stillwater." }
    "prism" { return "Set the Widgets theme to Stillwater." }
    "kitty" { return "Reload Kitty to apply Stillwater." }
    "ghostty" { return "Set theme = Stillwater in Ghostty config." }
    "rex" { return "Restart Rex." }
    "harbor" { return "Import Stillwater.harborstyle under Settings, Theme & appearance." }
    "btop" { return "Set color_theme to stillwater in btop.conf." }
    "fastfetch" { return "Open a new shell." }
    "windows-terminal" { return "Set the color scheme to Stillwater." }
    "starship" { return "Open a new PowerShell tab." }
    default { return "" }
  }
}

function Get-StillwaterPeekVersion([string]$Path) {
  if (-not $Path) { return "" }
  $file = $null
  if (Test-Path -LiteralPath $Path -PathType Leaf) {
    $file = $Path
  } elseif (Test-Path -LiteralPath $Path -PathType Container) {
    foreach ($name in @("package.json", "extension.toml", "color.ini", "Stillwater.theme.css", "meta.json", "manifest.json", "theme.json", "stillwater.json")) {
      $cand = Join-Path $Path $name
      if (Test-Path -LiteralPath $cand -PathType Leaf) {
        $file = $cand
        break
      }
    }
  }
  if (-not $file) { return "" }
  $text = Get-Content -Raw -LiteralPath $file
  foreach ($pattern in @(
      '(?m)^\s*"version"\s*:\s*"([0-9]+\.[0-9][0-9.]*)"',
      '(?m)^\s*version\s*=\s*"([0-9]+\.[0-9][0-9.]*)"',
      '@version\s+([0-9]+\.[0-9][0-9.]*)',
      '(?m)^\s*[;#]\s*version\s+([0-9]+\.[0-9][0-9.]*)'
    )) {
    $m = [regex]::Match($text, $pattern)
    if ($m.Success) { return $m.Groups[1].Value }
  }
  return ""
}

function Get-StillwaterStatusNote([string]$State, [string]$Installed = "") {
  if ($State -ne "update") { return "" }
  $wanted = Get-StillwaterVersion
  if ($Installed -and $Installed -ne $wanted) {
    return ("{0} to {1}" -f $Installed, $wanted)
  }
  return "Modified"
}

function Write-StillwaterCopyStatus([string]$Id, [string]$Label, [string]$App, [string]$State, [string[]]$Dests = @(), [string]$Bases = "", [string]$Base = "") {
  $installed = ""
  $destShow = ""
  foreach ($path in @($Dests)) {
    if (-not $path) { continue }
    if (-not $destShow) { $destShow = $path }
    $installed = Get-StillwaterPeekVersion $path
    if ($installed) { break }
  }
  Write-StillwaterStatus $Id $Label $App $State (Get-StillwaterStatusNote $State $installed) $destShow $Bases $Base
}

function Sort-StillwaterStatus([string[]]$Rows) {
  if (-not $Rows) { return @() }
  $Rows | ForEach-Object {
    $parts = $_.Split("|")
    [pscustomobject]@{
      Raw = $_
      AppRank = switch ($parts[2]) { "found" { 0 } "skip" { 1 } default { 2 } }
      ThemeRank = switch ($(if ($parts.Count -gt 3) { $parts[3] } else { "none" })) {
        "update" { 0 }
        "none" { 1 }
        "current" { 2 }
        default { 3 }
      }
      Label = $parts[1]
    }
  } | Sort-Object AppRank, ThemeRank, { $_.Label.ToLowerInvariant() } | ForEach-Object { $_.Raw }
}

function Test-StillwaterSameFile([string]$Src, [string]$Dest) {
  if (-not (Test-Path -LiteralPath $Src -PathType Leaf)) { return $false }
  if (-not (Test-Path -LiteralPath $Dest -PathType Leaf)) { return $false }
  $a = Get-FileHash -LiteralPath $Src -Algorithm SHA256
  $b = Get-FileHash -LiteralPath $Dest -Algorithm SHA256
  if ($a.Hash -eq $b.Hash) { return $true }
  $srcText = Get-StillwaterUnstamped ([System.IO.File]::ReadAllText($Src))
  return $srcText -ceq (Get-StillwaterUnstamped ([System.IO.File]::ReadAllText($Dest)))
}

# The version stamps version.ts writes. A release that changes nothing else in a
# file rewrites only these, so a copy that differs from its source only here is
# still current.
function Get-StillwaterUnstamped([string]$Text) {
  return [regex]::Replace($Text, '(?m)(^\s*"version"\s*:\s*"|^\s*version\s*=\s*"|@version\s+|^\s*[;#*]\s*version\s+)\d+\.\d+\.\d+', '${1}0.0.0')
}

function Test-StillwaterSameTree([string]$Src, [string]$Dest) {
  if (-not (Test-Path -LiteralPath $Src -PathType Container)) { return $false }
  if (-not (Test-Path -LiteralPath $Dest -PathType Container)) { return $false }
  $root = (Resolve-Path -LiteralPath $Src).Path.TrimEnd("\", "/")
  foreach ($file in Get-ChildItem -LiteralPath $Src -Recurse -File) {
    $rel = $file.FullName.Substring($root.Length).TrimStart("\", "/")
    $other = Join-Path $Dest $rel
    if (-not (Test-StillwaterSameFile $file.FullName $other)) { return $false }
  }
  return $true
}

function Get-StillwaterCopyState([string]$Src, [string]$Dest) {
  if (Test-Path -LiteralPath $Src -PathType Container) {
    if (-not (Test-Path -LiteralPath $Dest -PathType Container)) { return "none" }
    if (Test-StillwaterSameTree $Src $Dest) { return "current" }
    return "update"
  }
  if (-not (Test-Path -LiteralPath $Dest -PathType Leaf)) { return "none" }
  if (Test-StillwaterSameFile $Src $Dest) { return "current" }
  return "update"
}

function Merge-StillwaterThemeState([string[]]$States) {
  if (-not $States -or $States.Count -eq 0) { return "none" }
  $anyCurrent = $false
  $anyUpdate = $false
  $anyNone = $false
  foreach ($s in $States) {
    switch ($s) {
      "current" { $anyCurrent = $true }
      "update" { $anyUpdate = $true }
      default { $anyNone = $true }
    }
  }
  if ($anyUpdate) { return "update" }
  if ($anyCurrent -and $anyNone) { return "update" }
  if ($anyCurrent) { return "current" }
  return "none"
}

function Get-StillwaterPayloadState([string[]]$Pairs) {
  if (-not $Pairs -or $Pairs.Count -lt 2) { return "none" }
  $states = @()
  for ($i = 0; $i -lt $Pairs.Count; $i += 2) {
    $states += Get-StillwaterCopyState $Pairs[$i] $Pairs[$i + 1]
  }
  return (Merge-StillwaterThemeState $states)
}

function Get-StillwaterVsCodePayloadState([string]$Src, [string]$Dest) {
  $parent = Split-Path -Parent $Dest
  $keep = Split-Path -Leaf $Dest
  $state = Get-StillwaterPayloadState @(
    (Join-Path $Src "package.json"), (Join-Path $Dest "package.json"),
    (Join-Path $Src "themes"), (Join-Path $Dest "themes")
  )
  if ($state -eq "current") { return @{ Theme = "current"; Note = "" } }
  if ($state -eq "update") {
    return @{
      Theme = "update"
      Note = (Get-StillwaterStatusNote "update" (Get-StillwaterPeekVersion (Join-Path $Dest "package.json")))
    }
  }
  if (Test-Path -LiteralPath $parent -PathType Container) {
    $old = Get-ChildItem -LiteralPath $parent -Directory -ErrorAction SilentlyContinue |
      Where-Object { $_.Name -like "kayzel.stillwater-theme-*" -and $_.Name -ne $keep } |
      Select-Object -First 1
    if ($old) {
      $oldState = Get-StillwaterPayloadState @(
        (Join-Path $Src "package.json"), (Join-Path $old.FullName "package.json"),
        (Join-Path $Src "themes"), (Join-Path $old.FullName "themes")
      )
      if ($oldState -eq "current") { return @{ Theme = "current"; Note = "" } }
      $oldver = Get-StillwaterPeekVersion (Join-Path $old.FullName "package.json")
      if (-not $oldver) {
        $oldver = $old.Name -replace "^kayzel\.stillwater-theme-", ""
      }
      return @{ Theme = "update"; Note = (Get-StillwaterStatusNote "update" $oldver) }
    }
  }
  return @{ Theme = "none"; Note = "" }
}
