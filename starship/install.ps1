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

$Id = "starship"
$Label = "Starship"
$ThemeSrc = Join-Path $Root "starship\starship.toml"
$ProfileSrc = Join-Path $Root "starship\Microsoft.PowerShell_profile.ps1"

function Get-StarshipThemeDest {
  Join-Path $env:XDG_CONFIG_HOME "starship.toml"
}

function Get-StarshipProfileDest {
  Join-Path (Get-StillwaterDocuments) "PowerShell\Microsoft.PowerShell_profile.ps1"
}

function Test-StarshipFound {
  # The install replaces the PowerShell profile, so PowerShell alone, which every Windows has, is not enough.
  $profileDest = Get-StarshipProfileDest
  if ((Get-StillwaterPlatform) -ne "windows" -and -not (Test-Path -LiteralPath (Split-Path -Parent $profileDest) -PathType Container)) {
    return $false
  }
  if ((Test-StillwaterCommand "starship") -or (Test-Path -LiteralPath (Get-StarshipThemeDest) -PathType Leaf)) { return $true }
  return (Test-Path -LiteralPath $profileDest -PathType Leaf) -and [bool](Select-String -LiteralPath $profileDest -Pattern "starship init" -SimpleMatch -Quiet)
}

switch ($Action) {
  "status" {
    $app = if (Test-StarshipFound) { "found" } else { "skip" }
    $themeDest = Get-StarshipThemeDest
    $profileDest = Get-StarshipProfileDest
    $state = Get-StillwaterPayloadState @($ThemeSrc, $themeDest, $ProfileSrc, $profileDest)
    Write-StillwaterCopyStatus $Id $Label $app $state @($themeDest, $profileDest)
  }
  "owns" {
    if ($Only[0] -eq $Id) { Write-Output "yes" } else { Write-Output "no" }
  }
  "install" {
    $themeDest = Get-StarshipThemeDest
    $profileDest = Get-StarshipProfileDest
    Assert-StillwaterReadable @($themeDest, $profileDest)
    Copy-StillwaterConfig $ThemeSrc $themeDest
    Copy-StillwaterConfig $ProfileSrc $profileDest
    Write-Output $themeDest
  }
}
