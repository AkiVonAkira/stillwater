# Stillwater. kayzel.

# New terminal as administrator, in this folder.
function admin {
  $dir = (Get-Location).ProviderPath
  if (Get-Command wt -ErrorAction SilentlyContinue) {
    Start-Process wt -Verb RunAs -ArgumentList "-d `"$dir`""
  } else {
    Start-Process pwsh -Verb RunAs -ArgumentList "-NoExit -WorkingDirectory `"$dir`""
  }
}

if ($Host.Name -ne "ConsoleHost") { return }
try {
  if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return }
} catch { }

if (-not $env:STILLWATER_FETCHED -and -not ($env:CURSOR_AGENT -or $env:CLAUDECODE -or $env:CODEX_SANDBOX)) {
  $env:STILLWATER_FETCHED = "1"
  $extra = [Environment]::GetCommandLineArgs() | Select-Object -Skip 1
  $scripted = $extra | Where-Object {
    $_ -like '*.ps1' -or $_ -match '^(?i)-+(f|c|file|command|encodedcommand)$'
  }
  # Rex starts tabs as pwsh -NoExit -Command <shell integration>. -NoExit keeps it interactive.
  $stays = $extra | Where-Object { $_ -match '^(?i)-+noe(x|xi|xit)?$' }
  if ($stays -or -not $scripted) {
    if (Get-Command fastfetch -ErrorAction SilentlyContinue) {
      # Clear the "PowerShell 7.x" banner hosts print without -NoLogo.
      Clear-Host
      fastfetch
    } elseif (Get-Command neofetch -ErrorAction SilentlyContinue) {
      neofetch
    }
  }
}

if (Get-Command starship -ErrorAction SilentlyContinue) {
  Invoke-Expression (& starship init powershell)
}
if (Get-Command zoxide -ErrorAction SilentlyContinue) {
  Invoke-Expression (& { zoxide init powershell | Out-String })
}
if (Get-Module PSReadLine) {
  Set-PSReadLineOption -PredictionSource History -PredictionViewStyle ListView -BellStyle None
  Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
}
