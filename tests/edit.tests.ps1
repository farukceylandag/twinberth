. (Join-Path $PSScriptRoot 'support\Fakes.ps1')

function Get-WorkCommandFile([string]$Name) { Join-Path (Get-ProductRoot) "bin\$Name.cmd" }
function Get-WorkFile([string]$Name) { Join-Path (Get-ProductRoot) "instances\Work\$Name" }

Test-That 'the terminal command changes and goes away without rebuilding a running app' {
    . $script:Fakes
    $null = New-Work
    $script:calls = @(); $script:running = $true
    Assert-Equal 'ok' (Edit-Instance 'Work' @{ color = '0'; command = 'twinberth-test-other' }).code
    Assert-Equal $false (Test-Path (Get-WorkCommandFile 'twinberth-test-work'))
    Assert-Equal $true (Test-Path (Get-WorkCommandFile 'twinberth-test-other'))
    Assert-Equal 'ok' (Edit-Instance 'Work' @{ color = ''; command = '' }).code
    Assert-Equal $false (Test-Path (Get-WorkCommandFile 'twinberth-test-other'))
    Assert-Equal '' (Get-State 'Work').command
    Assert-Equal 0 @($script:calls | Where-Object { $_ -like 'register*' }).Count
    Clear-Env
}
Test-That 'a command that is not available is refused and nothing changes' {
    . $script:Fakes
    $null = New-Work
    Assert-Equal 'command_taken' (Edit-Instance 'Work' @{ color = '120'; command = 'claude' }).code
    Assert-Equal 'twinberth-test-work' (Get-State 'Work').command
    Assert-Equal '' (Get-State 'Work').color
    Clear-Env
}
Test-That 'a new colour rebuilds the app and its shortcut icon' {
    . $script:Fakes
    New-Png (Join-Path $script:source $script:Asset) 96 'Red'
    $null = New-Work
    Assert-Equal 'ok' (Edit-Instance 'Work' @{ color = '120'; command = 'twinberth-test-work' }).code
    Assert-Equal '120' (Get-State 'Work').color
    Assert-Equal $true (Test-Path (Get-WorkFile 'tint.ico'))
    Clear-Env
}
Test-That 'a refused rebuild keeps the old colour and command' {
    . $script:Fakes
    $null = New-Work
    $script:running = $true
    Assert-Equal 'running' (Edit-Instance 'Work' @{ color = '120'; command = 'twinberth-test-other' }).code
    Assert-Equal '' (Get-State 'Work').color
    Assert-Equal 'twinberth-test-work' (Get-State 'Work').command
    Assert-Equal $true (Test-Path (Get-WorkCommandFile 'twinberth-test-work'))
    Clear-Env
}
Test-That 'the list tells the size and whether a picture was chosen' {
    . $script:Fakes
    $null = New-Work @{ iconData = (New-IconData 'Lime') }
    $listed = @(Get-InstanceList)[0]
    Assert-Equal $true $listed.customIcon
    Assert-Equal $true ($listed.sizeMb -ge 1)
    Clear-Env
}
Test-That 'the log keeps what happened and stays small' {
    Write-EngineLog 'repair' 'Work' 'running' "Quit the app`r`nfirst."
    $log = Join-Path (Get-ProductRoot) 'engine.log'
    Assert-Equal $true ([IO.File]::ReadAllText($log) -match 'repair Work running Quit the app first\.')
    [IO.File]::WriteAllText($log, ("x`r`n" * 100000))
    Write-EngineLog 'repair' 'Work' 'ok' ''
    Assert-Equal $true ((Get-Item $log).Length -lt 150KB)
}

Test-That 'the tray, the shortcut and the desktop follow a new colour' {
    . $script:Fakes
    New-Png (Join-Path $script:source $script:Asset) 96 'Red'
    $tray = Join-Path $script:source 'app\resources\Tray-Win32.ico'
    [IO.Directory]::CreateDirectory((Split-Path $tray)) | Out-Null
    # Like the real one: a white mark on a transparent ground.
    Add-Type -AssemblyName System.Drawing
    $mark = New-Object Drawing.Bitmap 32, 32
    foreach ($x in 12..19) { foreach ($y in 12..19) { $mark.SetPixel($x, $y, [Drawing.Color]::White) } }
    $png = New-Object IO.MemoryStream; $mark.Save($png, [Drawing.Imaging.ImageFormat]::Png); $mark.Dispose()
    Save-Ico $tray $png.ToArray()
    $original = [Convert]::ToBase64String([IO.File]::ReadAllBytes($tray))
    $null = New-Work
    $copy = Join-Path (Get-State 'Work').appDir 'app\resources\Tray-Win32.ico'
    Assert-Equal $original ([Convert]::ToBase64String([IO.File]::ReadAllBytes($copy)))
    $script:iconsRefreshed = $false
    Assert-Equal 'ok' (Edit-Instance 'Work' @{ color = '120'; command = 'twinberth-test-work' }).code
    Assert-Equal 8 ([BitConverter]::ToUInt16([IO.File]::ReadAllBytes($copy), 4))
    # .NET Framework's Icon class misreads PNG pictures inside an ICO, so Windows' own decoder is asked.
    Add-Type -AssemblyName PresentationCore
    $stream = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($copy))
    $frame = (New-Object Windows.Media.Imaging.IconBitmapDecoder($stream, 'PreservePixelFormat', 'OnLoad')).Frames | Where-Object PixelWidth -eq 32 | Select-Object -First 1
    $image = New-Object Windows.Media.Imaging.FormatConvertedBitmap($frame, [Windows.Media.PixelFormats]::Bgra32, $null, 0)
    $pixels = New-Object byte[] 4096; $image.CopyPixels($pixels, 128, 0)
    Assert-Equal 0 $pixels[135]   # alpha of the pixel at 1,1
    $blue, $green, $red, $alpha = $pixels[2112..2115]   # the pixel at 16,16
    # Claude's orange turned by 120 degrees is green.
    Assert-Equal $true ($alpha -eq 255 -and $green -gt $red -and $green -gt $blue)
    Assert-Equal $true (Test-Path (Get-WorkFile 'tint.ico'))
    Assert-Equal $true $script:iconsRefreshed
    Clear-Env
}
Test-That 'a failed registration leaves the old shortcut icon' {
    . $script:Fakes
    New-Png (Join-Path $script:source $script:Asset) 96 'Red'
    $null = New-Work @{ color = '120' }
    $before = [IO.File]::ReadAllBytes((Get-WorkFile 'tint.ico'))
    $script:failRegister = $true
    Assert-Equal 'register_failed' (Edit-Instance 'Work' @{ color = '200'; command = 'twinberth-test-work' }).code
    Assert-Equal ([Convert]::ToBase64String($before)) ([Convert]::ToBase64String([IO.File]::ReadAllBytes((Get-WorkFile 'tint.ico'))))
    Assert-Equal '120' (Get-State 'Work').color
    Clear-Env
}

Test-That 'a foreign shortcut never costs the terminal command' {
    . $script:Fakes
    $null = New-Work
    $link = @(Get-ShortcutPaths (Get-State 'Work'))[0]
    [IO.File]::WriteAllText($link, 'someone else''s')
    try { $null = Edit-Instance 'Work' @{ color = ''; command = 'twinberth-test-other' } } catch { }
    Assert-Equal $true (Test-Path (Get-WorkCommandFile 'twinberth-test-other'))
    Assert-Equal $false (Test-Path (Get-WorkCommandFile 'twinberth-test-work'))
    Clear-Env
}
Test-That 'a colour change that was cut off is applied on the next try' {
    . $script:Fakes
    New-Png (Join-Path $script:source $script:Asset) 96 'Red'
    $null = New-Work
    $state = Get-State 'Work'
    Set-StateValue $state 'color' '120'; Set-StateValue $state 'lookPending' $true; Save-State $state
    $script:calls = @()
    Assert-Equal 'ok' (Edit-Instance 'Work' @{ color = '120'; command = 'twinberth-test-work' }).code
    Assert-Equal 1 @($script:calls | Where-Object { $_ -like 'register*' }).Count
    Assert-Equal $false ([bool](Get-State 'Work').lookPending)
    Clear-Env
}

Test-That 'a refused retry still remembers the cut-off change' {
    . $script:Fakes
    $null = New-Work
    $state = Get-State 'Work'
    Set-StateValue $state 'color' '120'; Set-StateValue $state 'lookPending' $true; Save-State $state
    $script:running = $true
    Assert-Equal 'running' (Edit-Instance 'Work' @{ color = '120'; command = 'twinberth-test-work' }).code
    Assert-Equal $true ([bool](Get-State 'Work').lookPending)
    Clear-Env
}

Test-That 'a rename moves the shortcuts and reaches the app' {
    . $script:Fakes
    $null = New-Work
    $old = @(Get-ShortcutPaths (Get-State 'Work'))
    Assert-Equal 'ok' (Edit-Instance 'Work' @{ name = 'Office'; color = '0'; command = 'twinberth-test-work' }).code
    Assert-Equal 'Office' (Get-State 'Work').displayName
    foreach ($path in $old) { Assert-Equal $false (Test-Path -LiteralPath $path) }
    foreach ($path in @(Get-ShortcutPaths (Get-State 'Work'))) { Assert-Equal $true (Test-Path -LiteralPath $path) }
    Assert-Equal $true ($script:registry['Twinberth.Work'].Text -match 'Office')
    Clear-Env
}
Test-That 'a rename that cannot happen leaves the old name' {
    . $script:Fakes
    $null = New-Work
    $null = New-Instance @{ name = 'Home'; command = 'twinberth-test-home' }
    Assert-Equal 'name_taken' (Edit-Instance 'Work' @{ name = 'Home'; color = '0'; command = 'twinberth-test-work' }).code
    $script:running = $true
    Assert-Equal 'running' (Edit-Instance 'Work' @{ name = 'Office'; color = '0'; command = 'twinberth-test-work' }).code
    Assert-Equal 'Work' (Get-State 'Work').displayName
    foreach ($path in @(Get-ShortcutPaths (Get-State 'Work'))) { Assert-Equal $true (Test-Path -LiteralPath $path) }
    Clear-Env
}

Test-That 'a rebuild that throws leaves the old name' {
    . $script:Fakes
    $null = New-Work
    function Update-InstanceFiles($Id, $Force) { throw 'disk full' }
    try { $null = Edit-Instance 'Work' @{ name = 'Office'; color = '0'; command = 'twinberth-test-work' } } catch { }
    Assert-Equal 'Work' (Get-State 'Work').displayName
    Clear-Env
}
