param(
  [Parameter(Mandatory = $true)]
  [ValidateSet("status", "owns", "install")]
  [string]$Action,
  [string[]]$Only = @()
)

$Root = $env:STILLWATER_ROOT
if (-not $Root) { $Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path) }
. (Join-Path $Root "install\lib.ps1")
Initialize-StillwaterPaths

$Id = "obsidian"
$Label = "Obsidian"
$SrcDir = Join-Path $Root "obsidian"

function Get-ObsidianConfigJsons {
  @(
    (Join-Path $env:XDG_CONFIG_HOME "obsidian\obsidian.json"),
    (Join-Path $env:APPDATA "obsidian\obsidian.json")
  )
}

# The vaults Obsidian knows that still exist. The theme goes inside each vault.
function Get-ObsidianVaults {
  foreach ($file in Get-ObsidianConfigJsons) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { continue }
    try {
      $json = Get-Content -Raw -LiteralPath $file | ConvertFrom-Json
      if ($json.vaults) {
        $json.vaults.PSObject.Properties | ForEach-Object { [string]$_.Value.path } |
          Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Container) }
      }
    } catch { }
  }
}

function Get-ObsidianThemeDest([string]$Vault) {
  Join-Path $Vault ".obsidian\themes\Stillwater"
}

function Test-ObsidianFound {
  return @(Get-ObsidianVaults).Count -gt 0
}

function Get-ObsidianFirstDest {
  foreach ($vault in Get-ObsidianVaults) {
    if ($vault) { return (Get-ObsidianThemeDest $vault) }
  }
  return (Join-Path $env:APPDATA "obsidian\themes\Stillwater")
}

switch ($Action) {
  "status" {
    $app = if (Test-ObsidianFound) { "found" } else { "skip" }
    $pairs = @()
    $dests = @((Get-ObsidianFirstDest))
    foreach ($vault in Get-ObsidianVaults) {
      if (-not $vault) { continue }
      $dest = Get-ObsidianThemeDest $vault
      $pairs += (Join-Path $SrcDir "manifest.json")
      $pairs += (Join-Path $dest "manifest.json")
      $pairs += (Join-Path $SrcDir "theme.css")
      $pairs += (Join-Path $dest "theme.css")
      $dests += $dest
    }
    $theme = Get-StillwaterPayloadState $pairs
    Write-StillwaterCopyStatus $Id $Label $app $theme $dests
  }
  "owns" {
    if ($Only[0] -eq $Id) { Write-Output "yes" } else { Write-Output "no" }
  }
  "install" {
    $written = @()
    $vaults = @(Get-ObsidianVaults)
    foreach ($vault in $vaults) { Assert-StillwaterReadable (Join-Path $vault ".obsidian\appearance.json") }
    foreach ($vault in $vaults) {
      if (-not $vault) { continue }
      $dest = Get-ObsidianThemeDest $vault
      Copy-StillwaterFile (Join-Path $SrcDir "manifest.json") (Join-Path $dest "manifest.json")
      Copy-StillwaterFile (Join-Path $SrcDir "theme.css") (Join-Path $dest "theme.css")
      Set-StillwaterJson (Join-Path $vault ".obsidian\appearance.json") "cssTheme" '"Stillwater"'
      $written += $dest
    }
    Write-Output ($written -join ", ")
  }
}
