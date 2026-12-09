# Claude Mascot for Windows: a floating mascot that follows what Claude Code is doing.
param(
    [string]$PetsRoot = (Join-Path $env:LOCALAPPDATA 'ClaudeMascot\pets'),
    [string]$EventRoot = (Join-Path $env:LOCALAPPDATA 'ClaudeMascot'),
    [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

[IO.Directory]::CreateDirectory($eventRoot) | Out-Null
# Only one mascot window at a time, even if the exe and Start-Mascot.cmd are both opened.
if (-not $SelfTest) {
    $script:instance = New-Object Threading.Mutex($false, 'Local\ClaudeMascot')
    if (-not $script:instance.WaitOne(0)) { exit 0 }
}
# Preferences (character, sound, always on top, position) survive restarts.
$prefsPath = Join-Path $eventRoot 'prefs.json'
$script:prefs = [PSCustomObject]@{ pet = $null; sound = $true; topmost = $true; left = $null; top = $null }
if (-not $SelfTest -and (Test-Path -LiteralPath $prefsPath)) {
    try {
        $saved = Get-Content -LiteralPath $prefsPath -Raw | ConvertFrom-Json
        foreach ($name in @('pet', 'sound', 'topmost', 'left', 'top')) {
            if ($saved.PSObject.Properties[$name]) { $script:prefs.$name = $saved.$name }
        }
    } catch { }
}
function Save-Prefs {
    if ($SelfTest) { return }
    try {
        $script:prefs.left = $window.Left
        $script:prefs.top = $window.Top
        [IO.File]::WriteAllText($prefsPath, ($script:prefs | ConvertTo-Json -Compress), (New-Object Text.UTF8Encoding($false)))
    } catch { }
}
# Sounds: put celebrate.wav, waiting.wav or failed.wav in the sounds folder to use your own.
$soundFolder = Join-Path $eventRoot 'sounds'
$media = Join-Path $env:WINDIR 'Media'
$defaultSounds = @{
    celebrate = Join-Path $media 'tada.wav'
    waiting = Join-Path $media 'Windows Notify System Generic.wav'
    failed = Join-Path $media 'Windows Critical Stop.wav'
}
$script:lastSound = [DateTime]::MinValue
function Play-Sound($state) {
    if ($SelfTest -or -not $script:prefs.sound) { return }
    if (([DateTime]::UtcNow - $script:lastSound).TotalSeconds -lt 1) { return }
    $script:lastSound = [DateTime]::UtcNow
    try {
        $file = Join-Path $soundFolder "$state.wav"
        if (-not (Test-Path -LiteralPath $file)) { $file = $defaultSounds[$state] }
        if ($file -and (Test-Path -LiteralPath $file)) {
            $script:player = New-Object Media.SoundPlayer $file
            $script:player.Play()
        }
        elseif ($state -eq 'failed') { [Media.SystemSounds]::Hand.Play() }
        else { [Media.SystemSounds]::Asterisk.Play() }
    } catch { }
}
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
    [Windows.MessageBox]::Show('Run Install-Windows.cmd in the claude-mascot folder first. / Once claude-mascot klasorundeki Install-Windows.cmd dosyasini calistir.') | Out-Null
    exit 1
}

$window = New-Object Windows.Window
$window.Title = 'Claude Mascot'
$window.Width = 192
$window.Height = 208
$window.WindowStyle = 'None'
$window.AllowsTransparency = $true
$window.Background = [Windows.Media.Brushes]::Transparent
$window.Topmost = [bool]$script:prefs.topmost
$window.ShowInTaskbar = $true
$window.Left = [Windows.SystemParameters]::WorkArea.Right - 210
$window.Top = [Windows.SystemParameters]::WorkArea.Bottom - 230
if ($null -ne $script:prefs.left -and $null -ne $script:prefs.top) {
    $window.Left = [double]$script:prefs.left
    $window.Top = [double]$script:prefs.top
}
# Brings the mascot back if it ended up off screen, for example after a monitor was unplugged.
function Keep-OnScreen {
    $left = [Windows.SystemParameters]::VirtualScreenLeft
    $top = [Windows.SystemParameters]::VirtualScreenTop
    $right = $left + [Windows.SystemParameters]::VirtualScreenWidth - $window.Width
    $bottom = $top + [Windows.SystemParameters]::VirtualScreenHeight - $window.Height
    $window.Left = [Math]::Min([Math]::Max($window.Left, $left), $right)
    $window.Top = [Math]::Min([Math]::Max($window.Top, $top), $bottom)
}
Keep-OnScreen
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
$script:ticks = 0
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
    $item.Add_Click({ Set-Pet $this.Tag; $script:prefs.pet = $this.Tag.Name; Save-Prefs })
    $menu.Items.Add($item) | Out-Null
}
$menu.Items.Add((New-Object Windows.Controls.Separator)) | Out-Null
$soundItem = New-Object Windows.Controls.MenuItem
$soundItem.Header = 'Sound / Ses'
$soundItem.IsCheckable = $true
$soundItem.IsChecked = [bool]$script:prefs.sound
$soundItem.Add_Click({ $script:prefs.sound = $soundItem.IsChecked; Save-Prefs; Play-Sound 'celebrate' })
$menu.Items.Add($soundItem) | Out-Null
$topItem = New-Object Windows.Controls.MenuItem
$topItem.Header = 'Always on top / Hep ustte'
$topItem.IsCheckable = $true
$topItem.IsChecked = [bool]$script:prefs.topmost
$topItem.Add_Click({ $script:prefs.topmost = $topItem.IsChecked; $window.Topmost = $topItem.IsChecked; Save-Prefs })
$menu.Items.Add($topItem) | Out-Null
$menu.Items.Add((New-Object Windows.Controls.Separator)) | Out-Null
$close = New-Object Windows.Controls.MenuItem
$close.Header = 'Close / Kapat'
$close.Add_Click({ $window.Close() })
$menu.Items.Add($close) | Out-Null
$startPet = @($pets | Where-Object { $_.Name -eq $script:prefs.pet })
Set-Pet $(if ($startPet.Count -gt 0) { $startPet[0] } else { $pets[0] })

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
    Keep-OnScreen
    Save-Prefs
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
                    'waiting' { $script:mode = 'waiting'; $script:modeUntil = [DateTime]::UtcNow.AddMinutes(10); Play-Sound 'waiting' }
                    'idle' { $script:mode = 'idle' }
                    'celebrate' { $script:mode = 'idle'; $script:burstRow = 8; $script:burstUntil = [DateTime]::UtcNow.AddSeconds(3); $script:frame = 0; Play-Sound 'celebrate' }
                    'failed' { $script:mode = 'idle'; $script:burstRow = 5; $script:burstUntil = [DateTime]::UtcNow.AddSeconds(3); $script:frame = 0; Play-Sound 'failed' }
                }
            }
            Remove-Item -LiteralPath $file.FullName -Force -ErrorAction SilentlyContinue
        } catch { }
    }
    # Other always-on-top windows (taskbar, full-screen apps) can cover the mascot, so it reclaims the top every few seconds.
    $script:ticks++
    if ($script:prefs.topmost -and -not $script:dragging -and -not $menu.IsOpen -and $script:ticks % 25 -eq 0) {
        $window.Topmost = $false
        $window.Topmost = $true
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
$window.Add_Closed({ $timer.Stop(); Save-Prefs })
$timer.Start()
[void]$window.ShowDialog()
