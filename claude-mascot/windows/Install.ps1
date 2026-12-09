# Installs Claude Mascot for Windows: the mascots, ClaudeMascot.exe, shortcuts and the Claude Code hooks.
param(
    [string]$SettingsPath = (Join-Path $env:USERPROFILE '.claude/settings.json'),
    [string]$InstallPath = (Join-Path $env:LOCALAPPDATA 'ClaudeMascot'),
    [switch]$NoShortcuts,
    # The Claude Code plugin brings its own hooks, so it installs without touching settings.json.
    [switch]$NoSettings
)
$ErrorActionPreference = 'Stop'

# Builds a small launcher exe with the C# compiler that ships with Windows (.NET Framework 4).
function Build-Exe([string]$Output, [string]$IconPng) {
    $csc = @(
        (Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'),
        (Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe')
    ) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $csc) { throw 'The .NET Framework C# compiler was not found.' }
    $work = Join-Path ([IO.Path]::GetTempPath()) ('claude-mascot-' + [Guid]::NewGuid().ToString('N'))
    [IO.Directory]::CreateDirectory($work) | Out-Null
    try {
        # Icon: the first idle frame, centred on a 256 x 256 canvas and stored as a PNG icon.
        Add-Type -AssemblyName System.Drawing
        $sheet = [Drawing.Image]::FromFile($IconPng)
        $canvas = New-Object Drawing.Bitmap 256, 256
        $graphics = [Drawing.Graphics]::FromImage($canvas)
        $graphics.InterpolationMode = 'HighQualityBicubic'
        $graphics.DrawImage($sheet, (New-Object Drawing.Rectangle 9, 0, 236, 256), (New-Object Drawing.Rectangle 0, 0, 192, 208), [Drawing.GraphicsUnit]::Pixel)
        $graphics.Dispose(); $sheet.Dispose()
        $png = New-Object IO.MemoryStream
        $canvas.Save($png, [Drawing.Imaging.ImageFormat]::Png); $canvas.Dispose()
        $bytes = $png.ToArray()
        $ico = New-Object IO.MemoryStream
        $writer = New-Object IO.BinaryWriter $ico
        $writer.Write([UInt16]0); $writer.Write([UInt16]1); $writer.Write([UInt16]1)
        $writer.Write([Byte]0); $writer.Write([Byte]0); $writer.Write([Byte]0); $writer.Write([Byte]0)
        $writer.Write([UInt16]1); $writer.Write([UInt16]32); $writer.Write([UInt32]$bytes.Length); $writer.Write([UInt32]22)
        $writer.Write($bytes); $writer.Flush()
        $iconPath = Join-Path $work 'ClaudeMascot.ico'
        [IO.File]::WriteAllBytes($iconPath, $ico.ToArray())
        $exe = Join-Path $work 'ClaudeMascot.exe'
        $source = Join-Path $PSScriptRoot 'Launcher.cs'
        $result = & $csc /nologo /target:winexe /optimize+ "/win32icon:$iconPath" "/out:$exe" /reference:System.Windows.Forms.dll $source 2>&1
        if ($LASTEXITCODE) {
            # Older compilers reject PNG icons; an exe without the icon still works.
            $result = & $csc /nologo /target:winexe /optimize+ "/out:$exe" /reference:System.Windows.Forms.dll $source 2>&1
        }
        if ($LASTEXITCODE -or -not (Test-Path -LiteralPath $exe)) { throw "Compiling ClaudeMascot.exe failed: $result" }
        Copy-Item -LiteralPath $exe -Destination $Output -Force
    } finally {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function New-Shortcut([string]$Path, [string]$Target) {
    $shell = New-Object -ComObject WScript.Shell
    $link = $shell.CreateShortcut($Path)
    $link.TargetPath = $Target
    $link.WorkingDirectory = Split-Path $Target -Parent
    $link.Description = 'Claude Mascot'
    $link.Save()
}

try {
    $repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    $catalog = Get-Content -LiteralPath (Join-Path $repo 'pets.json') -Raw | ConvertFrom-Json
    if ($catalog.Count -eq 0) { throw 'The mascot catalog is empty.' }
    # Validate every bundled image before installing anything.
    foreach ($pet in $catalog) {
        if ($pet.slug -notmatch '^[a-z0-9-]+$') { throw 'Invalid mascot folder name.' }
        $bytes = [IO.File]::ReadAllBytes((Join-Path $repo "assets/pets/$($pet.slug).png"))
        if ([BitConverter]::ToString($bytes, 0, 8) -ne '89-50-4E-47-0D-0A-1A-0A' -or
            [BitConverter]::ToString($bytes, 16, 4) -ne '00-00-06-00' -or [BitConverter]::ToString($bytes, 20, 4) -ne '00-00-08-F0') {
            throw "Invalid sprite sheet for $($pet.name). Download and extract the complete ZIP again."
        }
    }
    $encoding = New-Object Text.UTF8Encoding($false)
    foreach ($pet in $catalog) {
        $folder = Join-Path $InstallPath "pets/$($pet.slug)"
        [IO.Directory]::CreateDirectory($folder) | Out-Null
        Copy-Item -LiteralPath (Join-Path $repo "assets/pets/$($pet.slug).png") -Destination (Join-Path $folder 'spritesheet.png') -Force
        $metadata = @{ displayName = $pet.name; spritesheetPath = 'spritesheet.png' } | ConvertTo-Json
        [IO.File]::WriteAllText((Join-Path $folder 'pet.json'), $metadata, $encoding)
    }
    Write-Host "Installed $($catalog.Count) mascots."
    foreach ($file in @('Mascot.ps1', 'Claude-Event.ps1', 'Claude-Status.ps1', 'Start-Mascot.cmd')) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $InstallPath -Force
    }
    [IO.Directory]::CreateDirectory((Join-Path $InstallPath 'sounds')) | Out-Null

    # The exe is a convenience; Start-Mascot.cmd still works if it cannot be built.
    $launcher = Join-Path $InstallPath 'Start-Mascot.cmd'
    try {
        Get-Process -Name ClaudeMascot -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Build-Exe (Join-Path $InstallPath 'ClaudeMascot.exe') (Join-Path $repo 'assets/pets/sora.png')
        $launcher = Join-Path $InstallPath 'ClaudeMascot.exe'
        Write-Host "Built $launcher"
    } catch {
        Write-Warning "ClaudeMascot.exe could not be built, Start-Mascot.cmd will be used instead. $($_.Exception.Message)"
    }
    if (-not $NoShortcuts) {
        New-Shortcut (Join-Path ([Environment]::GetFolderPath('Programs')) 'Claude Mascot.lnk') $launcher
        New-Shortcut (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Claude Mascot.lnk') $launcher
        Write-Host 'Added Claude Mascot to the Start menu and the desktop.'
    }

    if (-not $NoSettings) {
        $settingsDir = Split-Path $SettingsPath -Parent
        [IO.Directory]::CreateDirectory($settingsDir) | Out-Null
        if (Test-Path -LiteralPath $SettingsPath) {
            $settings = Get-Content -LiteralPath $SettingsPath -Raw | ConvertFrom-Json
            if ($null -eq $settings -or $settings -isnot [PSCustomObject]) { throw 'Claude settings must be a JSON object.' }
            Copy-Item -LiteralPath $SettingsPath -Destination ($SettingsPath + '.claude-mascot-backup-' + [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss-ffff'))
        } else { $settings = [PSCustomObject]@{} }
        if (-not $settings.PSObject.Properties['hooks']) { $settings | Add-Member -NotePropertyName hooks -NotePropertyValue ([PSCustomObject]@{}) }
        if ($settings.hooks -isnot [PSCustomObject]) { throw 'Claude hooks must be a JSON object.' }
        $scriptPath = (Join-Path $InstallPath 'Claude-Event.ps1').Replace('\', '/')
        $quotedPath = "'" + $scriptPath.Replace("'", "'\''") + "'"
        # The older Anime Mascot companion reacted to the same events; its hooks are replaced so only one mascot reacts.
        $legacyPath = (Join-Path $env:LOCALAPPDATA 'AnimeMascot\Claude-Event.ps1').Replace('\', '/')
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
                        $_.command.IndexOf($legacyPath, [StringComparison]::OrdinalIgnoreCase) -ge 0)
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
        # The status line feeds the usage bar under the mascot. A status line the user already had keeps showing.
        $statusScript = (Join-Path $InstallPath 'Claude-Status.ps1').Replace('\', '/')
        $statusCommand = "powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File '" + $statusScript.Replace("'", "'\''") + "'"
        $statusLine = $settings.PSObject.Properties['statusLine']
        if ($statusLine -and $statusLine.Value -is [PSCustomObject]) {
            $previous = [string]$statusLine.Value.command
            if ($previous -and $previous.IndexOf($statusScript, [StringComparison]::OrdinalIgnoreCase) -lt 0) {
                [IO.File]::WriteAllText((Join-Path $InstallPath 'statusline-previous.txt'), $previous, (New-Object Text.UTF8Encoding($false)))
                Write-Host 'Your existing Claude Code status line is kept and still shown.'
            }
            $statusLine.Value | Add-Member -NotePropertyName type -NotePropertyValue 'command' -Force
            $statusLine.Value | Add-Member -NotePropertyName command -NotePropertyValue $statusCommand -Force
        } else {
            $settings | Add-Member -NotePropertyName statusLine -NotePropertyValue ([PSCustomObject]@{ type = 'command'; command = $statusCommand; padding = 0 }) -Force
        }
        $temp = $SettingsPath + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
        [IO.File]::WriteAllText($temp, ($settings | ConvertTo-Json -Depth 100), (New-Object Text.UTF8Encoding($false)))
        if (Test-Path -LiteralPath $SettingsPath) {
            $replaceBackup = $SettingsPath + '.claude-mascot-replaced-' + [Guid]::NewGuid().ToString('N')
            [IO.File]::Replace($temp, $SettingsPath, $replaceBackup)
            Remove-Item -LiteralPath $replaceBackup -Force -ErrorAction SilentlyContinue
        }
        else { [IO.File]::Move($temp, $SettingsPath) }
    }
    Write-Host ''
    Write-Host 'Claude Mascot installed. Restart Claude Code, then open Claude Mascot from the desktop or Start menu.'
    Write-Host 'Claude Mascot kuruldu. Claude Code''u yeniden baslat, sonra masaustundeki Claude Mascot''u ac.'
    Write-Host "Folder: $InstallPath"
} catch {
    Write-Error $_
    exit 1
}
