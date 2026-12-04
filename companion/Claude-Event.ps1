param([Parameter(Mandatory = $true)][ValidateSet('working', 'celebrate')][string]$State)

# Hooks must never block Claude if the companion is unavailable.
try {
    $folder = Join-Path $env:LOCALAPPDATA 'AnimeMascot'
    [IO.Directory]::CreateDirectory($folder) | Out-Null
    $eventFile = Join-Path $folder ('event-' + [Guid]::NewGuid().ToString('N') + '.json')
    $event = @{ state = $State; time = [DateTime]::UtcNow.ToString('o') } | ConvertTo-Json -Compress
    [IO.File]::WriteAllText($eventFile, $event, (New-Object Text.UTF8Encoding($false)))
} catch { }
exit 0
