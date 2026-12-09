param([Parameter(Mandatory = $true)][ValidateSet('idle', 'working', 'waiting', 'celebrate', 'failed')][string]$State)

# Hooks must never block Claude if the companion is unavailable.
try {
    $folder = Join-Path $env:LOCALAPPDATA 'ClaudeMascot'
    [IO.Directory]::CreateDirectory($folder) | Out-Null
    $eventFile = Join-Path $folder ('event-' + [Guid]::NewGuid().ToString('N') + '.json')
    $temporary = $eventFile + '.tmp'
    $event = @{ state = $State; time = [DateTime]::UtcNow.ToString('o') } | ConvertTo-Json -Compress
    [IO.File]::WriteAllText($temporary, $event, (New-Object Text.UTF8Encoding($false)))
    [IO.File]::Move($temporary, $eventFile)
    Get-ChildItem -LiteralPath $folder -Filter 'event-*.json' -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTimeUtc -lt [DateTime]::UtcNow.AddDays(-1) } |
        Remove-Item -Force -ErrorAction SilentlyContinue
} catch { }
exit 0
