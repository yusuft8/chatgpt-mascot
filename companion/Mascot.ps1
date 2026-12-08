param(
    [string]$PetsRoot = $(if ($env:CODEX_HOME) { Join-Path $env:CODEX_HOME 'pets' } else { Join-Path $env:USERPROFILE '.codex/pets' }),
    [string]$EventRoot = (Join-Path $env:LOCALAPPDATA 'AnimeMascot'),
    [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

[IO.Directory]::CreateDirectory($eventRoot) | Out-Null
$pets = @(Get-ChildItem -LiteralPath $petsRoot -Directory -ErrorAction SilentlyContinue | ForEach-Object {
    $manifest = Join-Path $_.FullName 'pet.json'
    if (Test-Path -LiteralPath $manifest) {
        try {
            $info = Get-Content -LiteralPath $manifest -Raw | ConvertFrom-Json
            $imagePath = Join-Path $_.FullName $info.spritesheetPath
            if (Test-Path -LiteralPath $imagePath) {
                [PSCustomObject]@{ Name = $info.displayName; Path = $imagePath }
            }
        } catch { }
    }
} | Sort-Object Name)
if ($pets.Count -eq 0) {
    [Windows.MessageBox]::Show('Run Install-All.cmd first to install the mascots.') | Out-Null
    exit 1
}

$window = New-Object Windows.Window
$window.Title = 'Anime Mascot'
$window.Width = 192
$window.Height = 208
$window.WindowStyle = 'None'
$window.AllowsTransparency = $true
$window.Background = [Windows.Media.Brushes]::Transparent
$window.Topmost = $true
$window.ShowInTaskbar = $true
$window.Left = [Windows.SystemParameters]::WorkArea.Right - 210
$window.Top = [Windows.SystemParameters]::WorkArea.Bottom - 230
$image = New-Object Windows.Controls.Image
$image.Stretch = 'Fill'
$window.Content = $image
$menu = New-Object Windows.Controls.ContextMenu
$window.ContextMenu = $menu
$script:atlas = $null
$script:row = 0
$script:frame = 0
# Sprite rows: 0 idle, 1/2 carry right/left, 5 failed, 6 waiting, 7 working, 8 celebrate.
$frameCounts = @{ 0 = 6; 1 = 8; 2 = 8; 5 = 8; 6 = 6; 7 = 6; 8 = 6 }
$script:mode = 'idle'
$script:modeUntil = [DateTime]::MinValue
$script:burstRow = 8
$script:burstUntil = [DateTime]::MinValue
$script:lastX = 0
$script:dragging = $false
$script:dragStart = $null
$script:windowStart = $null

function Set-Pet($pet) {
    $bitmap = New-Object Windows.Media.Imaging.BitmapImage
    $bitmap.BeginInit()
    $bitmap.CacheOption = 'OnLoad'
    $bitmap.UriSource = New-Object Uri($pet.Path, [UriKind]::Absolute)
    $bitmap.EndInit()
    $bitmap.Freeze()
    $script:atlas = $bitmap
    $script:frame = 0
}
foreach ($pet in $pets) {
    $item = New-Object Windows.Controls.MenuItem
    $item.Header = $pet.Name
    $item.Tag = $pet
    $item.Add_Click({ Set-Pet $this.Tag })
    $menu.Items.Add($item) | Out-Null
}
$menu.Items.Add((New-Object Windows.Controls.Separator)) | Out-Null
$close = New-Object Windows.Controls.MenuItem
$close.Header = 'Close / Kapat'
$close.Add_Click({ $window.Close() })
$menu.Items.Add($close) | Out-Null
Set-Pet $pets[0]

Add-Type -AssemblyName System.Windows.Forms
function Move-Pet($position) {
    $transform = [Windows.PresentationSource]::FromVisual($window).CompositionTarget.TransformFromDevice
    $point = $transform.Transform((New-Object Windows.Point $position.X, $position.Y))
    $window.Left = $script:windowStart.X + $point.X - $script:dragStart.X
    $window.Top = $script:windowStart.Y + $point.Y - $script:dragStart.Y
    if ($position.X -gt $script:lastX) { $script:row = 1 }
    elseif ($position.X -lt $script:lastX) { $script:row = 2 }
    $script:lastX = $position.X
}
$image.Add_MouseLeftButtonDown({
    $position = [Windows.Forms.Cursor]::Position
    $transform = [Windows.PresentationSource]::FromVisual($window).CompositionTarget.TransformFromDevice
    $script:dragStart = $transform.Transform((New-Object Windows.Point $position.X, $position.Y))
    $script:windowStart = New-Object Windows.Point $window.Left, $window.Top
    $script:lastX = $position.X
    $script:dragging = $image.CaptureMouse()
})
$image.Add_MouseMove({
    if (-not $script:dragging) { return }
    Move-Pet ([Windows.Forms.Cursor]::Position)
})
$image.Add_MouseLeftButtonUp({
    $script:dragging = $false
    $script:row = 0
    $image.ReleaseMouseCapture()
})
$image.Add_LostMouseCapture({ $script:dragging = $false; $script:row = 0 })
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(120)
$tick = {
    foreach ($file in @(Get-ChildItem -LiteralPath $eventRoot -Filter 'event-*.json' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTimeUtc)) {
        try {
            $event = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
            if (([DateTime]::UtcNow - $file.LastWriteTimeUtc).TotalSeconds -lt 10) {
                switch ($event.state) {
                    'working' { $script:mode = 'working'; $script:modeUntil = [DateTime]::UtcNow.AddMinutes(10) }
                    'waiting' { $script:mode = 'waiting'; $script:modeUntil = [DateTime]::UtcNow.AddMinutes(10) }
                    'idle' { $script:mode = 'idle' }
                    'celebrate' { $script:mode = 'idle'; $script:burstRow = 8; $script:burstUntil = [DateTime]::UtcNow.AddSeconds(3); $script:frame = 0 }
                    'failed' { $script:mode = 'idle'; $script:burstRow = 5; $script:burstUntil = [DateTime]::UtcNow.AddSeconds(3); $script:frame = 0 }
                }
            }
            Remove-Item -LiteralPath $file.FullName -Force -ErrorAction SilentlyContinue
        } catch { }
    }
    # A turn interrupted with Esc sends no Stop event, so working and waiting expire on their own.
    if ($script:mode -ne 'idle' -and [DateTime]::UtcNow -ge $script:modeUntil) { $script:mode = 'idle' }
    if (-not $script:dragging) {
        if ([DateTime]::UtcNow -lt $script:burstUntil) { $script:row = $script:burstRow }
        elseif ($script:mode -eq 'working') { $script:row = 7 }
        elseif ($script:mode -eq 'waiting') { $script:row = 6 }
        else { $script:row = 0 }
    }
    $count = $frameCounts[$script:row]
    $script:frame = ($script:frame + 1) % $count
    $rect = New-Object Windows.Int32Rect ($script:frame * 192), ($script:row * 208), 192, 208
    $image.Source = New-Object Windows.Media.Imaging.CroppedBitmap $script:atlas, $rect
}
$timer.Add_Tick($tick)
if ($SelfTest) {
    $window.Show()
    & $tick
    if ($null -eq $image.Source -or $script:row -ne 0) { throw 'Initial frame did not render.' }
    if ($pets.Count -gt 1) {
        $menu.Items[1].RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.MenuItem]::ClickEvent)))
        if ($script:atlas.UriSource.LocalPath -ne $pets[1].Path) { throw 'Character selection failed.' }
    }
    $transform = [Windows.PresentationSource]::FromVisual($window).CompositionTarget.TransformFromDevice
    $script:dragStart = $transform.Transform((New-Object Windows.Point 100, 100))
    $script:windowStart = New-Object Windows.Point $window.Left, $window.Top
    $script:lastX = 100
    $script:dragging = $true
    Move-Pet (New-Object Drawing.Point 120, 100)
    & $tick
    if ($script:row -ne 1 -or $window.Left -le $script:windowStart.X) { throw 'Right carry failed.' }
    Move-Pet (New-Object Drawing.Point 90, 100)
    & $tick
    if ($script:row -ne 2 -or $window.Left -ge $script:windowStart.X) { throw 'Left carry failed.' }
    $script:dragging = $false
    $testEvent = Join-Path $eventRoot ('event-' + [Guid]::NewGuid().ToString('N') + '.json')
    [IO.File]::WriteAllText($testEvent, '{"state":"celebrate"}')
    & $tick
    if ($script:row -ne 8 -or (Test-Path -LiteralPath $testEvent)) { throw 'Celebration event failed.' }
    $script:burstUntil = [DateTime]::MinValue
    foreach ($check in @(@('working', 7), @('waiting', 6), @('idle', 0), @('failed', 5))) {
        $testEvent = Join-Path $eventRoot ('event-' + [Guid]::NewGuid().ToString('N') + '.json')
        [IO.File]::WriteAllText($testEvent, ('{"state":"' + $check[0] + '"}'))
        & $tick
        if ($script:row -ne $check[1]) { throw "The $($check[0]) event did not play row $($check[1])." }
    }
    $window.Close()
    Write-Output 'PASS: window, character selection, both carry directions and all Claude Code events'
    return
}
$window.Add_Closed({ $timer.Stop() })
$timer.Start()
[void]$window.ShowDialog()
