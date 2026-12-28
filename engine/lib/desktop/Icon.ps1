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
