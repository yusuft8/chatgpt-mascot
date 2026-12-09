# Claude Code status line: saves the usage data (context, plan limits, cost) for the mascot's usage bar,
# then prints the user's previous status line, or a short summary if there was none.
param([string]$Folder = (Join-Path $env:LOCALAPPDATA 'ClaudeMascot'))
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
[Console]::InputEncoding = New-Object Text.UTF8Encoding($false)
$raw = [Console]::In.ReadToEnd()
try {
    [IO.Directory]::CreateDirectory($Folder) | Out-Null
    $target = Join-Path $Folder 'usage.json'
    $temporary = $target + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
    [IO.File]::WriteAllText($temporary, $raw, (New-Object Text.UTF8Encoding($false)))
    Move-Item -LiteralPath $temporary -Destination $target -Force
} catch { }

# The installer keeps the status line the user had before, so it still shows.
$previousFile = Join-Path $Folder 'statusline-previous.txt'
if (Test-Path -LiteralPath $previousFile) {
    try {
        $previous = (Get-Content -LiteralPath $previousFile -Raw).Trim()
        if ($previous) {
            $bash = Get-Command bash.exe -ErrorAction SilentlyContinue
            $output = if ($bash) { $raw | & $bash.Source -c $previous } else { $raw | powershell.exe -NoLogo -NoProfile -Command $previous }
            $output | ForEach-Object { Write-Output $_ }
            exit 0
        }
    } catch { }
}
try {
    $data = $raw | ConvertFrom-Json
    $parts = @()
    if ($data.model.display_name) { $parts += $data.model.display_name }
    if ($null -ne $data.context_window.used_percentage) { $parts += ('Bağlam %' + [Math]::Round([double]$data.context_window.used_percentage)) }
    if ($null -ne $data.rate_limits.five_hour.used_percentage) { $parts += ('5 saat %' + [Math]::Round([double]$data.rate_limits.five_hour.used_percentage)) }
    if ($null -ne $data.rate_limits.seven_day.used_percentage) { $parts += ('Hafta %' + [Math]::Round([double]$data.rate_limits.seven_day.used_percentage)) }
    Write-Output ($parts -join ' · ')
} catch { }
exit 0
