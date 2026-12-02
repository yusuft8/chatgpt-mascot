[CmdletBinding()]
param(
    [string]$Destination = $(if ($env:CODEX_HOME) { Join-Path $env:CODEX_HOME 'pets' } else { Join-Path $env:USERPROFILE '.codex/pets' })
)

$ErrorActionPreference = 'Stop'
$installedCount = 0
try {
    $catalog = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'pets.json') -Raw | ConvertFrom-Json
    if ($catalog.Count -eq 0) { throw 'The mascot catalog is empty.' }
    # Validate every bundled image before updating any installed mascot.
    foreach ($pet in $catalog) {
        if ($pet.slug -notmatch '^[a-z0-9-]+$') { throw 'Invalid mascot folder name.' }
        $source = Join-Path $PSScriptRoot "assets/pets/$($pet.slug).png"
        $bytes = [IO.File]::ReadAllBytes($source)
        $signature = [BitConverter]::ToString($bytes, 0, 8)
        $width = [BitConverter]::ToString($bytes, 16, 4)
        $height = [BitConverter]::ToString($bytes, 20, 4)
        if ($signature -ne '89-50-4E-47-0D-0A-1A-0A' -or $width -ne '00-00-06-00' -or $height -ne '00-00-08-F0') {
            throw "Invalid sprite sheet for $($pet.name). Download and extract the complete ZIP again."
        }
    }
    $destinationPath = [IO.Path]::GetFullPath($Destination)
    [IO.Directory]::CreateDirectory($destinationPath) | Out-Null
    $backupRoot = Join-Path ([IO.Path]::GetDirectoryName($destinationPath)) ('pet-backups/' + [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss-ffff'))
    $encoding = New-Object Text.UTF8Encoding($false)
    foreach ($pet in $catalog) {
        $folder = Join-Path $destinationPath $pet.slug
        [IO.Directory]::CreateDirectory($folder) | Out-Null
        $sprite = Join-Path $folder 'spritesheet.png'
        $manifest = Join-Path $folder 'pet.json'
        foreach ($existing in @($sprite, $manifest)) {
            if (Test-Path -LiteralPath $existing) {
                $backup = Join-Path $backupRoot $pet.slug
                [IO.Directory]::CreateDirectory($backup) | Out-Null
                Copy-Item -LiteralPath $existing -Destination $backup
            }
        }
        $source = Join-Path $PSScriptRoot "assets/pets/$($pet.slug).png"
        $spriteTemp = Join-Path $folder ([Guid]::NewGuid().ToString() + '.png')
        Copy-Item -LiteralPath $source -Destination $spriteTemp
        if (Test-Path -LiteralPath $sprite) { [IO.File]::Replace($spriteTemp, $sprite, (Join-Path $backupRoot "$($pet.slug)/spritesheet.png")) }
        else { [IO.File]::Move($spriteTemp, $sprite) }
        $metadata = @{ displayName = $pet.name; spriteVersionNumber = 2; spritesheetPath = 'spritesheet.png' } | ConvertTo-Json
        $manifestTemp = Join-Path $folder ([Guid]::NewGuid().ToString() + '.json')
        [IO.File]::WriteAllText($manifestTemp, $metadata, $encoding)
        if (Test-Path -LiteralPath $manifest) { [IO.File]::Replace($manifestTemp, $manifest, (Join-Path $backupRoot "$($pet.slug)/pet.json")) }
        else { [IO.File]::Move($manifestTemp, $manifest) }
        $installedCount++
        Write-Host "Installed $($pet.name)"
    }
    Write-Host ""
    Write-Host "Installed all $installedCount mascots."
    Write-Host "Open Codex Settings > Mini and pets, refresh the list, and select a mascot."
    Write-Host "Turkce: Ayarlar > Mini ve maskotlar listesini yenileyip bir karakter sec."
    if (Test-Path -LiteralPath $backupRoot) { Write-Host "Previous versions saved in $backupRoot" }
} catch {
    Write-Host "Installation stopped after $installedCount mascots. $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Extract the complete ZIP to a folder and run Install-All.cmd again.'
    exit 1
}
