# Turns every hue by the same angle and keeps the brightness.
function Get-HueMatrix([int]$Degrees) {
    Add-Type -AssemblyName System.Drawing
    $radians = $Degrees * [Math]::PI / 180
    $cos = [Math]::Cos($radians); $k = (1 - $cos) / 3; $s = [Math]::Sin($radians) * [Math]::Sqrt(1 / 3)
    $matrix = New-Object Drawing.Imaging.ColorMatrix
    $matrix.Matrix00 = $cos + $k; $matrix.Matrix01 = $k + $s; $matrix.Matrix02 = $k - $s
    $matrix.Matrix10 = $k - $s; $matrix.Matrix11 = $cos + $k; $matrix.Matrix12 = $k + $s
    $matrix.Matrix20 = $k + $s; $matrix.Matrix21 = $k - $s; $matrix.Matrix22 = $cos + $k
    $matrix
}

function Set-IconColor([string]$AssetsDir, [int]$Degrees) {
    if (-not ($Degrees % 360) -or -not (Test-Path -LiteralPath $AssetsDir)) { return }
    Add-Type -AssemblyName System.Drawing
    $attributes = New-Object Drawing.Imaging.ImageAttributes
    $attributes.SetColorMatrix((Get-HueMatrix $Degrees))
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

# Claude's orange, turned the way the app icon is turned.
function Get-TintColor([int]$Degrees) {
    $m = Get-HueMatrix $Degrees
    $r = 217; $g = 119; $b = 87
    $channel = { param($value) [int][Math]::Max(0, [Math]::Min(255, $value)) }
    [Drawing.Color]::FromArgb(
        (& $channel ($r * $m.Matrix00 + $g * $m.Matrix10 + $b * $m.Matrix20)),
        (& $channel ($r * $m.Matrix01 + $g * $m.Matrix11 + $b * $m.Matrix21)),
        (& $channel ($r * $m.Matrix02 + $g * $m.Matrix12 + $b * $m.Matrix22)))
}

# The largest picture of an ICO with every visible pixel in one colour: the shape and its edges stay.
function Get-PaintedIcon([string]$Path, $Color) {
    Add-Type -AssemblyName PresentationCore
    $stream = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($Path))
    $decoder = New-Object Windows.Media.Imaging.IconBitmapDecoder($stream, 'PreservePixelFormat', 'OnLoad')
    $frame = $decoder.Frames | Sort-Object PixelWidth, { $_.Format.BitsPerPixel } | Select-Object -Last 1
    $image = New-Object Windows.Media.Imaging.FormatConvertedBitmap($frame, [Windows.Media.PixelFormats]::Bgra32, $null, 0)
    $stride = 4 * $image.PixelWidth
    $pixels = New-Object byte[] ($stride * $image.PixelHeight)
    $image.CopyPixels($pixels, $stride, 0)
    for ($i = 0; $i -lt $pixels.Length; $i += 4) { $pixels[$i] = $Color.B; $pixels[$i + 1] = $Color.G; $pixels[$i + 2] = $Color.R }
    $painted = [Windows.Media.Imaging.BitmapSource]::Create($image.PixelWidth, $image.PixelHeight, 96, 96,
        [Windows.Media.PixelFormats]::Bgra32, $null, $pixels, $stride)
    $encoder = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($painted))
    $result = New-Object IO.MemoryStream
    $encoder.Save($result)
    , $result.ToArray()
    $result.Dispose(); $stream.Dispose()
}

# The tray shows the app's own mark without a tile, so only its colour tells instances apart.
# A chosen picture replaces the mark.
function Set-TrayIcon([string]$AppDir, $State) {
    $custom = Test-Path -LiteralPath (Get-CustomIconPath $State.id)
    $degrees = [int]("0" + $State.color) % 360
    if (-not $custom -and -not $degrees) { return }
    foreach ($name in 'Tray-Win32.ico', 'Tray-Win32-Dark.ico') {
        $file = Join-Path $AppDir "app\resources\$name"
        if (-not (Test-Path -LiteralPath $file)) { continue }
        if ($custom) {
            $logo = Get-AppLogo (Join-Path $AppDir 'assets')
            if ($logo) { Save-Ico $file ([IO.File]::ReadAllBytes($logo.FullName)) }
        }
        else { Save-Ico $file (Get-PaintedIcon $file (Get-TintColor $degrees)) }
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
