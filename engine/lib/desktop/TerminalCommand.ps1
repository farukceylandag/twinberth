function Get-CommandBase($State) { Join-Path (Get-ProductRoot) "bin\$($State.command)" }

function New-TerminalCommand($State) {
    $base = Get-CommandBase $State
    [IO.Directory]::CreateDirectory((Split-Path $base)) | Out-Null
    $userHome = (Get-UserHome).TrimEnd('\') + '\'
    $config = [string]$State.configDir
    $relative = if ($config.StartsWith($userHome, [StringComparison]::OrdinalIgnoreCase)) { $config.Substring($userHome.Length) }

    $cmdDir = if ($relative) { '%USERPROFILE%\' + $relative.Replace('%', '%%') } else { $config.Replace('%', '%%') }
    $cmd = @(
        '@echo off'
        'setlocal DisableDelayedExpansion'
        'set "NoDefaultCurrentDirectoryInExePath=1"'
        'for /f "delims==" %%v in (''set ANTHROPIC_ 2^>nul'') do set "%%v="'
        "set `"CLAUDE_CONFIG_DIR=$cmdDir`""
        'where claude >nul 2>nul || (echo Claude Code is not installed 1>&2 & exit /b 9009)'
        'claude %*'
    ) -join "`r`n"
    $oem = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)
    [IO.File]::WriteAllText("$base.cmd", "$cmd`r`n", $oem)

    $literal = { param($t) "'" + $t.Replace("'", "'\''") + "'" }
    $shDir = if ($relative) { '"$USERPROFILE"/' + (& $literal $relative.Replace('\', '/')) } else { & $literal $config.Replace('\', '/') }
    $sh = @(
        '#!/bin/sh'
        'for v in $(env | sed -n ''s/^\(ANTHROPIC_[A-Za-z0-9_]*\)=.*/\1/p''); do unset "$v"; done'
        "command -v claude >/dev/null 2>&1 || { echo 'Claude Code is not installed' >&2; exit 127; }"
        "CLAUDE_CONFIG_DIR=$shDir exec claude `"`$@`""
    ) -join "`n"
    [IO.File]::WriteAllText($base, "$sh`n", (New-Object Text.UTF8Encoding $false))
}

function Remove-TerminalCommand($State) {
    if (-not $State.command) { return }
    $base = Get-CommandBase $State
    foreach ($path in "$base.cmd", $base) { if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force } }
}

function Test-CommandNameFree([string]$Name) {
    if ($Name -cnotmatch '^[a-z0-9][a-z0-9-]{0,40}$' -or $Name -eq 'claude') { return $false }
    $builtIn = 'assoc', 'call', 'cls', 'copy', 'date', 'del', 'echo', 'endlocal', 'erase', 'exit', 'for', 'ftype', 'goto', 'if', 'md', 'mklink', 'move', 'path', 'pause', 'prompt', 'rd', 'rem', 'ren', 'set', 'setlocal', 'shift', 'start', 'time', 'title', 'type', 'ver', 'verify', 'vol'
    if ($builtIn -contains $Name) { return $false }
    if (@(Get-AllStates | Where-Object command -eq $Name).Count) { return $false }
    -not (Get-Command -Name $Name -ErrorAction SilentlyContinue)
}
