. (Join-Path $PSScriptRoot 'support\Fakes.ps1')

function New-Png([string]$Path, [int]$Size, [string]$Colour) {
    Add-Type -AssemblyName System.Drawing
    [IO.Directory]::CreateDirectory((Split-Path $Path)) | Out-Null
    $bitmap = New-Object Drawing.Bitmap $Size, $Size
    $graphics = [Drawing.Graphics]::FromImage($bitmap)
    $graphics.Clear([Drawing.Color]::FromName($Colour))
    $bitmap.Save($Path, [Drawing.Imaging.ImageFormat]::Png)
    $graphics.Dispose(); $bitmap.Dispose()
}
function Get-Corner([string]$Path) {
    Add-Type -AssemblyName System.Drawing
    $stream = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($Path))
    $bitmap = New-Object Drawing.Bitmap $stream
    "$($bitmap.Width):$($bitmap.GetPixel(0, 0).Name)"
    $bitmap.Dispose(); $stream.Dispose()
}
function New-IconData([string]$Colour) {
    $png = Join-Path $env:TWINBERTH_HOME "$Colour.png"
    New-Png $png 256 $Colour
    [IO.File]::WriteAllText("$png.txt", [Convert]::ToBase64String([IO.File]::ReadAllBytes($png)))
    "$png.txt"
}
$script:Asset = 'assets\Square44x44Logo.targetsize-96.png'
function Get-WorkCorner { Get-Corner (Join-Path (Get-State 'Work').appDir $script:Asset) }

Test-That 'a chosen picture replaces the app icons and survives a repair' {
    . $script:Fakes
    New-Png (Join-Path $script:source $script:Asset) 96 'Red'
    Assert-Equal 'ok' (New-Work @{ iconData = (New-IconData 'Lime') }).code
    Assert-Equal '96:ff00ff00' (Get-WorkCorner)
    Assert-Equal $true (Test-Path (Join-Path (Get-ProductRoot) 'instances\Work\icon.ico'))
    Assert-Equal 'ok' (Repair-Instance 'Work').code
    Assert-Equal '96:ff00ff00' (Get-WorkCorner)
    Clear-Env
}
Test-That 'the icon of an existing app can be changed and put back' {
    . $script:Fakes
    New-Png (Join-Path $script:source $script:Asset) 96 'Red'
    $null = New-Work
    Assert-Equal 'ok' (Edit-Instance 'Work' @{ command = 'twinberth-test-work'; iconData = (New-IconData 'Blue') }).code
    Assert-Equal '96:ff0000ff' (Get-WorkCorner)
    Assert-Equal 'ok' (Edit-Instance 'Work' @{ command = 'twinberth-test-work'; iconData = '' }).code
    Assert-Equal '96:ffff0000' (Get-WorkCorner)
    Assert-Equal $false (Test-Path (Join-Path (Get-ProductRoot) 'instances\Work\icon.png'))
    Clear-Env
}
Test-That 'a file that is not a picture is refused before anything changes' {
    . $script:Fakes
    $bad = Join-Path $env:TWINBERTH_HOME 'bad.txt'
    [IO.File]::WriteAllText($bad, 'bm90IGEgcGljdHVyZQ==')
    Assert-Equal 'bad_icon' (New-Work @{ iconData = $bad }).code
    Assert-Equal $false (Test-Path (Get-ProductRoot))
    Clear-Env
}
Test-That 'a running app keeps its old icon' {
    . $script:Fakes
    New-Png (Join-Path $script:source $script:Asset) 96 'Red'
    $null = New-Work @{ iconData = (New-IconData 'Lime') }
    $script:running = $true
    Assert-Equal 'running' (Edit-Instance 'Work' @{ command = 'twinberth-test-work'; iconData = (New-IconData 'Blue') }).code
    $script:running = $false
    Assert-Equal 'ok' (Repair-Instance 'Work').code
    Assert-Equal '96:ff00ff00' (Get-WorkCorner)
    Clear-Env
}

function Get-ShortcutIcon {
    $copy = Join-Path $env:TWINBERTH_HOME 'read.lnk'
    Copy-Item -LiteralPath (Join-Path $env:TWINBERTH_DESKTOP 'Work.lnk') $copy -Force
    (New-Object -ComObject WScript.Shell).CreateShortcut($copy).IconLocation
}

Test-That 'the chosen colour reaches the shortcut' {
    . $script:Fakes
    New-Png (Join-Path $script:source $script:Asset) 96 'Red'
    Assert-Equal 'ok' (New-Work @{ color = 120 }).code
    Assert-Equal $true ((Get-ShortcutIcon) -like '%USERPROFILE%\*\tint.ico,0')
    Clear-Env
}
Test-That 'a shortcut names the chosen picture relative to the user folder' {
    . $script:Fakes
    Assert-Equal 'ok' (New-Work @{ iconData = (New-IconData 'Lime') }).code
    Assert-Equal $true ((Get-ShortcutIcon) -like '%USERPROFILE%\*\icon.ico,0')
    Clear-Env
}
Test-That 'a picture that is not square keeps its shape' {
    Add-Type -AssemblyName System.Drawing
    $bitmap = New-Object Drawing.Bitmap 200, 100
    $graphics = [Drawing.Graphics]::FromImage($bitmap); $graphics.Clear([Drawing.Color]::Lime); $graphics.Dispose()
    $png = Get-ScaledPng $bitmap 100 100
    $bitmap.Dispose()
    $stream = New-Object IO.MemoryStream(, $png)
    $result = New-Object Drawing.Bitmap $stream
    Assert-Equal 0 $result.GetPixel(50, 5).A
    Assert-Equal 'ff00ff00' $result.GetPixel(50, 50).Name
    $result.Dispose(); $stream.Dispose()
}
