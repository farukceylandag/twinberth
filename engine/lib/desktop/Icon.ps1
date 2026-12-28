function Set-IconColor([string]$AssetsDir, [int]$Degrees) {
    if (-not ($Degrees % 360) -or -not (Test-Path -LiteralPath $AssetsDir)) { return }
    Add-Type -AssemblyName System.Drawing
    $radians = $Degrees * [Math]::PI / 180
    $cos = [Math]::Cos($radians); $k = (1 - $cos) / 3; $s = [Math]::Sin($radians) * [Math]::Sqrt(1 / 3)
    $matrix = New-Object Drawing.Imaging.ColorMatrix
    $matrix.Matrix00 = $cos + $k; $matrix.Matrix01 = $k + $s; $matrix.Matrix02 = $k - $s
    $matrix.Matrix10 = $k - $s; $matrix.Matrix11 = $cos + $k; $matrix.Matrix12 = $k + $s
    $matrix.Matrix20 = $k + $s; $matrix.Matrix21 = $k - $s; $matrix.Matrix22 = $cos + $k
    $attributes = New-Object Drawing.Imaging.ImageAttributes
    $attributes.SetColorMatrix($matrix)
    foreach ($file in [IO.Directory]::GetFiles($AssetsDir, '*.png')) {
        $stream = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($file))
        $image = [Drawing.Image]::FromStream($stream)
        $result = New-Object Drawing.Bitmap $image.Width, $image.Height
        $graphics = [Drawing.Graphics]::FromImage($result)
        $area = New-Object Drawing.Rectangle 0, 0, $image.Width, $image.Height
        $graphics.DrawImage($image, $area, 0, 0, $image.Width, $image.Height, [Drawing.GraphicsUnit]::Pixel, $attributes)
        $result.Save($file, [Drawing.Imaging.ImageFormat]::Png)
        $graphics.Dispose(); $result.Dispose(); $image.Dispose(); $stream.Dispose()
    }
    $attributes.Dispose()
}


# The picture a person chose is kept with the instance, so updates and repairs can put it back.
function Get-CustomIconPath([string]$Id, [string]$Extension = 'png') { Join-Path (Split-Path (Get-StatePath $Id)) "icon.$Extension" }

# $DataFile holds a base64 picture. Returns its PNG bytes, or nothing when it is not a usable picture.
function Read-IconData([string]$DataFile) {
    try {
        if ((Get-Item -LiteralPath $DataFile).Length -gt 2MB) { return }
        Add-Type -AssemblyName System.Drawing
        $stream = New-Object IO.MemoryStream(, [Convert]::FromBase64String([IO.File]::ReadAllText($DataFile).Trim()))
        $image = [Drawing.Image]::FromStream($stream)
        $png = Get-ScaledPng $image 256 256
        $image.Dispose(); $stream.Dispose()
        , $png
    }
    catch { }
}

# The picture, centred with its shape kept, on a transparent canvas of the given size.
function Get-ScaledPng($Image, [int]$Width, [int]$Height) {
    $bitmap = New-Object Drawing.Bitmap $Width, $Height
    $graphics = [Drawing.Graphics]::FromImage($bitmap)
    $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $scale = [Math]::Min($Width / $Image.Width, $Height / $Image.Height)
    $drawnWidth = [int][Math]::Round($Image.Width * $scale); $drawnHeight = [int][Math]::Round($Image.Height * $scale)
    # Without mirrored sampling at the border the outermost pixels come out half transparent.
    $attributes = New-Object Drawing.Imaging.ImageAttributes
    $attributes.SetWrapMode([Drawing.Drawing2D.WrapMode]::TileFlipXY)
    $area = New-Object Drawing.Rectangle ([int](($Width - $drawnWidth) / 2)), ([int](($Height - $drawnHeight) / 2)), $drawnWidth, $drawnHeight
    $graphics.DrawImage($Image, $area, 0, 0, $Image.Width, $Image.Height, [Drawing.GraphicsUnit]::Pixel, $attributes)
    $attributes.Dispose()
    $result = New-Object IO.MemoryStream
    $bitmap.Save($result, [Drawing.Imaging.ImageFormat]::Png)
    $graphics.Dispose(); $bitmap.Dispose()
    , $result.ToArray()
    $result.Dispose()
}

# Saves the picture as PNG for the app and as ICO for the shortcuts.
function Save-CustomIcon([string]$Id, [byte[]]$Png) {
    [IO.File]::WriteAllBytes((Get-CustomIconPath $Id), $Png)
    Save-Ico (Get-CustomIconPath $Id 'ico') $Png
}

function Get-TintIconPath([string]$Id) { Join-Path (Split-Path (Get-StatePath $Id)) 'tint.ico' }

# The sizes Windows asks for: the tray and small lists use the little ones.
$script:IcoSizes = 16, 20, 24, 32, 40, 48, 64, 256

function Save-Ico([string]$Path, [byte[]]$Png) {
    Add-Type -AssemblyName System.Drawing
    $stream = New-Object IO.MemoryStream(, $Png)
    $image = [Drawing.Image]::FromStream($stream)
    $entries = @(foreach ($size in $script:IcoSizes) { , (Get-ScaledPng $image $size $size) })
    $image.Dispose(); $stream.Dispose()

    $ico = New-Object IO.MemoryStream
    $writer = New-Object IO.BinaryWriter $ico
    foreach ($value in 0, 1, $entries.Count) { $writer.Write([uint16]$value) }
    $offset = 6 + 16 * $entries.Count
    for ($i = 0; $i -lt $entries.Count; $i++) {
        $side = [byte]($script:IcoSizes[$i] % 256)   # 0 stands for 256
        $writer.Write($side); $writer.Write($side); $writer.Write([uint16]0)
        $writer.Write([uint16]1); $writer.Write([uint16]32)
        $writer.Write([int]$entries[$i].Length); $writer.Write([int]$offset)
        $offset += $entries[$i].Length
    }
    foreach ($entry in $entries) { $writer.Write([byte[]]$entry) }
    [IO.File]::WriteAllBytes($Path, $ico.ToArray())
    $writer.Dispose()
}

# The app's own largest small logo, as it looks after recolouring.
function Get-AppLogo([string]$AssetsDir) {
    Get-ChildItem -LiteralPath $AssetsDir -Filter *.png -ErrorAction SilentlyContinue |
        Sort-Object { $_.Name -eq 'Square44x44Logo.targetsize-96.png' }, Length | Select-Object -Last 1
}

# Shortcuts need an ICO of their own: the app's executable keeps the original colour.
function Save-TintIcon($State) {
    Remove-Item -LiteralPath (Get-TintIconPath $State.id) -Force -ErrorAction SilentlyContinue
    if ((Test-Path -LiteralPath (Get-CustomIconPath $State.id)) -or -not ([int]("0" + $State.color) % 360)) { return }
    $logo = Get-AppLogo (Join-Path $State.appDir 'assets')
    if ($logo) { Save-Ico (Get-TintIconPath $State.id) ([IO.File]::ReadAllBytes($logo.FullName)) }
}

# The tray shows its own black and white glyph, which cannot tell instances apart.
function Set-TrayIcon([string]$AppDir, $State) {
    if (-not (Test-Path -LiteralPath (Get-CustomIconPath $State.id)) -and -not ([int]("0" + $State.color) % 360)) { return }
    $logo = Get-AppLogo (Join-Path $AppDir 'assets')
    if (-not $logo) { return }
    foreach ($name in 'Tray-Win32.ico', 'Tray-Win32-Dark.ico') {
        $file = Join-Path $AppDir "app\resources\$name"
        if (Test-Path -LiteralPath $file) { Save-Ico $file ([IO.File]::ReadAllBytes($logo.FullName)) }
    }
}

function Remove-CustomIcon([string]$Id) {
    foreach ($extension in 'png', 'ico') { Remove-Item -LiteralPath (Get-CustomIconPath $Id $extension) -Force -ErrorAction SilentlyContinue }
}

# Puts the chosen picture over every icon of the app copy, each at its own size.
function Set-IconImage([string]$AssetsDir, [string]$PngPath) {
    if (-not (Test-Path -LiteralPath $AssetsDir)) { return }
    Add-Type -AssemblyName System.Drawing
    $source = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($PngPath))
    $picture = [Drawing.Image]::FromStream($source)
    foreach ($file in [IO.Directory]::GetFiles($AssetsDir, '*.png')) {
        $stream = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($file))
        $current = [Drawing.Image]::FromStream($stream)
        $width = $current.Width; $height = $current.Height
        $current.Dispose(); $stream.Dispose()
        [IO.File]::WriteAllBytes($file, (Get-ScaledPng $picture $width $height))
    }
    $picture.Dispose(); $source.Dispose()
}
