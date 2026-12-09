# Claude Code plugin SessionStart hook: keeps the installed mascot in step with the plugin and opens it.
# Runs in the background (async), so it never slows Claude down; every failure is logged and ignored.
param([string]$InstallPath = (Join-Path $env:LOCALAPPDATA 'ClaudeMascot'))
$log = Join-Path $InstallPath 'session-start.log'
try {
    [IO.Directory]::CreateDirectory($InstallPath) | Out-Null
    $repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    # Reinstall only when the plugin's files changed (a plugin update) or the install is incomplete.
    $sources = @('Mascot.ps1', 'Claude-Event.ps1', 'Claude-Status.ps1', 'Launcher.cs', 'Install.ps1') | ForEach-Object { Join-Path $PSScriptRoot $_ }
    $sources += Join-Path $repo 'pets.json'
    $sha = [Security.Cryptography.SHA256]::Create()
    $hashes = foreach ($file in $sources) { [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes($file))) }
    $stamp = ($hashes -join ';')
    $stampFile = Join-Path $InstallPath 'plugin-version.txt'
    $current = if (Test-Path -LiteralPath $stampFile) { [IO.File]::ReadAllText($stampFile) } else { '' }
    $complete = (Test-Path -LiteralPath (Join-Path $InstallPath 'Mascot.ps1')) -and (Test-Path -LiteralPath (Join-Path $InstallPath 'pets'))
    if ($current -ne $stamp -or -not $complete) {
        $firstInstall = -not (Test-Path -LiteralPath (Join-Path $InstallPath 'Mascot.ps1'))
        $arguments = @{ InstallPath = $InstallPath; NoSettings = $true; NoShortcuts = (-not $firstInstall) }
        & (Join-Path $PSScriptRoot 'Install.ps1') @arguments *> $log
        [IO.File]::WriteAllText($stampFile, $stamp)
    }
    # Mascot.ps1 allows only one window, so starting it when it is already open does nothing.
    $script = Join-Path $InstallPath 'Mascot.ps1'
    Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList @(
        '-NoLogo', '-NoProfile', '-NonInteractive', '-WindowStyle', 'Hidden', '-ExecutionPolicy', 'Bypass', '-STA', '-File', "`"$script`"")
} catch {
    try { Add-Content -LiteralPath $log -Value ("{0} {1}" -f [DateTime]::Now.ToString('s'), $_) } catch { }
}
exit 0
