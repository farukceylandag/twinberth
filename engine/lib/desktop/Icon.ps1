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

# Shortcuts need an ICO of their own: the app's executable keeps the original colour.
function Save-TintIcon([string]$Id, [string]$AssetsDir, [int]$Degrees) {
    Remove-Item -LiteralPath (Get-TintIconPath $Id) -Force -ErrorAction SilentlyContinue
    if (-not ($Degrees % 360)) { return }
    $asset = Get-ChildItem -LiteralPath $AssetsDir -Filter *.png -ErrorAction SilentlyContinue |
        Sort-Object { $_.Name -eq 'Square44x44Logo.targetsize-96.png' }, Length | Select-Object -Last 1
    if (-not $asset) { return }
    Add-Type -AssemblyName System.Drawing
    $stream = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($asset.FullName))
    $image = [Drawing.Image]::FromStream($stream)
    Save-Ico (Get-TintIconPath $Id) (Get-ScaledPng $image 256 256)
    $image.Dispose(); $stream.Dispose()
}

function Save-Ico([string]$Path, [byte[]]$Png) {
    # ICO header for one 256x256 PNG entry: reserved, type, count, size 0 = 256, planes, bits, length, offset.
    $header = [byte[]](0, 0, 1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 32, 0) + [BitConverter]::GetBytes([int]$Png.Length) + [BitConverter]::GetBytes([int]22)
    [IO.File]::WriteAllBytes($Path, [byte[]]($header + $Png))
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
