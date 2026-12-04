param(
    [string]$PluginPath = (Join-Path $env:USERPROFILE '.config/opencode/plugins/anime-mascot'),
    [string]$CompanionPath = (Join-Path $env:LOCALAPPDATA 'AnimeMascot'),
    [string]$PetsPath = $(if ($env:CODEX_HOME) { Join-Path $env:CODEX_HOME 'pets' } else { Join-Path $env:USERPROFILE '.codex/pets' })
)
$ErrorActionPreference = 'Stop'
try {
    $packRoot = Split-Path $PSScriptRoot -Parent
    & (Join-Path $packRoot 'Install-All.ps1') -Destination $PetsPath
    if ($LASTEXITCODE) { throw 'Mascot installation failed.' }
    [IO.Directory]::CreateDirectory($CompanionPath) | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Mascot.ps1') -Destination $CompanionPath -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Start-Mascot.cmd') -Destination $CompanionPath -Force
    [IO.Directory]::CreateDirectory($PluginPath) | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'opencode-plugin/index.js') -Destination $PluginPath -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'opencode-plugin/package.json') -Destination $PluginPath -Force
    Write-Host 'OpenCode companion installed. Restart OpenCode and open Start-Mascot.cmd.'
    Write-Host 'Right-click the mascot to choose a character.'
} catch {
    Write-Error $_
    exit 1
}
