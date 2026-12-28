function Get-ShortcutPaths($State) {
    $desktop = if ($env:TWINBERTH_DESKTOP) { $env:TWINBERTH_DESKTOP } else { [Environment]::GetFolderPath('Desktop') }
    $start = if ($env:TWINBERTH_STARTMENU) { $env:TWINBERTH_STARTMENU } else { [Environment]::GetFolderPath('Programs') }
    $name = $State.displayName
    foreach ($char in [IO.Path]::GetInvalidFileNameChars()) { $name = $name.Replace([string]$char, ' ') }
    $name = $name.Trim().TrimEnd('.')
    Join-Path $desktop "$name.lnk"
    Join-Path $start "$name.lnk"
}

# WScript.Shell garbles anything outside the ANSI code page, so it only ever sees ASCII: a temp name
# in the public folder, and paths written relative to %USERPROFILE%.
function Get-ShortcutTemp {
    $dir = if ($env:PUBLIC) { $env:PUBLIC } else { [IO.Path]::GetTempPath() }
    Join-Path $dir "twinberth-$([guid]::NewGuid().ToString('N')).lnk"
}

function Get-LauncherRelative([string]$Id) { ".$script:ProductName\instances\$Id\launch.ps1" }

function Test-OwnShortcut([string]$Path, $State) {
    $temp = Get-ShortcutTemp
    Copy-Item -LiteralPath $Path $temp
    try { (New-Object -ComObject WScript.Shell).CreateShortcut($temp).Arguments.Contains((Get-LauncherRelative $State.id)) }
    catch { $false }
    finally { Remove-Item -LiteralPath $temp -Force }
}

function New-Shortcuts($State, [switch]$SkipExisting) {
    $paths = @()
    foreach ($path in Get-ShortcutPaths $State) {
        if (-not (Test-Path -LiteralPath $path) -or (Test-OwnShortcut $path $State)) { $paths += $path }
        elseif ($SkipExisting) { $path }   # reported back, left as it is
        else { throw "name_taken: a shortcut already exists at $path" }
    }
    $null = Write-Launcher $State
    foreach ($path in $paths) {
        [IO.Directory]::CreateDirectory((Split-Path $path)) | Out-Null
        $temp = Get-ShortcutTemp
        $link = (New-Object -ComObject WScript.Shell).CreateShortcut($temp)
        $link.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $link.Arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -Command `"& (Join-Path `$env:USERPROFILE '$(Get-LauncherRelative $State.id)')`""
        $icon = @((Get-CustomIconPath $State.id 'ico'), (Get-TintIconPath $State.id)) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
        if (-not $icon) { $icon = Join-Path $State.appDir 'app\Claude.exe' }
        $userHome = (Get-UserHome).TrimEnd('\')
        if ($icon.StartsWith("$userHome\", [StringComparison]::OrdinalIgnoreCase)) { $icon = '%USERPROFILE%' + $icon.Substring($userHome.Length) }
        $link.IconLocation = "$icon,0"
        $link.Save()
        Move-Item -LiteralPath $temp -Destination $path -Force
    }
}

function Remove-Shortcuts($State) {
    foreach ($path in Get-ShortcutPaths $State) {
        if ((Test-Path -LiteralPath $path) -and (Test-OwnShortcut $path $State)) { Remove-Item -LiteralPath $path -Force }
    }
}
