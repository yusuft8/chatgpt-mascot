param(
    [string]$SettingsPath = (Join-Path $env:USERPROFILE '.claude/settings.json'),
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
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Claude-Event.ps1') -Destination $CompanionPath -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Start-Mascot.cmd') -Destination $CompanionPath -Force
    $settingsDir = Split-Path $SettingsPath -Parent
    [IO.Directory]::CreateDirectory($settingsDir) | Out-Null
    if (Test-Path -LiteralPath $SettingsPath) {
        $settings = Get-Content -LiteralPath $SettingsPath -Raw | ConvertFrom-Json
        if ($null -eq $settings -or $settings -isnot [PSCustomObject]) { throw 'Claude settings must be a JSON object.' }
        Copy-Item -LiteralPath $SettingsPath -Destination ($SettingsPath + '.anime-mascot-backup-' + [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss-ffff'))
    } else { $settings = [PSCustomObject]@{} }
    if (-not $settings.PSObject.Properties['hooks']) { $settings | Add-Member -NotePropertyName hooks -NotePropertyValue ([PSCustomObject]@{}) }
    if ($settings.hooks -isnot [PSCustomObject]) { throw 'Claude hooks must be a JSON object.' }
    $scriptPath = (Join-Path $CompanionPath 'Claude-Event.ps1').Replace('\', '/')
    $quotedPath = "'" + $scriptPath.Replace("'", "'\''") + "'"
    # Each Claude Code event is mapped to a mascot animation. Async hooks never slow Claude down.
    $mappings = @(
        @{ Event = 'UserPromptSubmit'; State = 'working' },
        @{ Event = 'PostToolUse'; State = 'working' },
        @{ Event = 'Notification'; Matcher = 'permission_prompt'; State = 'waiting' },
        @{ Event = 'Notification'; Matcher = 'idle_prompt'; State = 'idle' },
        @{ Event = 'Stop'; State = 'celebrate' },
        @{ Event = 'StopFailure'; State = 'failed' }
    )
    foreach ($eventName in @('UserPromptSubmit', 'PostToolUse', 'Notification', 'Stop', 'StopFailure')) {
        $property = $settings.hooks.PSObject.Properties[$eventName]
        $existing = if ($property) { @($property.Value) } else { @() }
        $preserved = @()
        foreach ($group in $existing) {
            $ours = @($group.hooks | Where-Object {
                $_.command -and ($_.command.IndexOf($scriptPath, [StringComparison]::OrdinalIgnoreCase) -ge 0 -or
                    $_.command.IndexOf($quotedPath, [StringComparison]::OrdinalIgnoreCase) -ge 0)
            })
            if ($ours.Count -eq 0) { $preserved += $group; continue }
            $group.hooks = @($group.hooks | Where-Object { $_ -notin $ours })
            if ($group.hooks.Count -gt 0) { $preserved += $group }
        }
        foreach ($mapping in @($mappings | Where-Object { $_.Event -eq $eventName })) {
            $command = "powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File $quotedPath -State $($mapping.State)"
            $hook = [PSCustomObject]@{ type = 'command'; command = $command; timeout = 5; async = $true }
            $group = [PSCustomObject]@{ hooks = @($hook) }
            if ($mapping.Matcher) { $group = [PSCustomObject]@{ matcher = $mapping.Matcher; hooks = @($hook) } }
            $preserved += $group
        }
        if ($property) { $property.Value = @($preserved) }
        elseif ($preserved.Count -gt 0) { $settings.hooks | Add-Member -NotePropertyName $eventName -NotePropertyValue @($preserved) }
    }
    $temp = $SettingsPath + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
    [IO.File]::WriteAllText($temp, ($settings | ConvertTo-Json -Depth 100), (New-Object Text.UTF8Encoding($false)))
    if (Test-Path -LiteralPath $SettingsPath) {
        $replaceBackup = $SettingsPath + '.anime-mascot-replaced-' + [Guid]::NewGuid().ToString('N')
        [IO.File]::Replace($temp, $SettingsPath, $replaceBackup)
    }
    else { [IO.File]::Move($temp, $SettingsPath) }
    Write-Host 'Claude Code companion installed. Start Start-Mascot.cmd in the AnimeMascot folder.'
    Write-Host "Companion folder: $CompanionPath"
    Write-Host 'Restart Claude Code. Right-click the mascot to choose a character.'
} catch {
    Write-Error $_
    exit 1
}
