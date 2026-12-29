function New-ShellState {
    $state = @{ id = 'Work'; displayName = 'İş 仕事'; alias = 'work.exe'; command = 'work'; appDir = (Join-Path $env:TWINBERTH_HOME 'app dir')
        configDir = (Join-Path $env:TWINBERTH_HOME '.claude-work'); shareHistoryWith = ''; shareRulesWith = ''; sourceVersion = '1.0.0.0' }
    Save-State $state
    Get-State 'Work'
}
function Set-ShortcutFolders { $env:TWINBERTH_DESKTOP = Join-Path $env:TWINBERTH_HOME 'Desktop'; $env:TWINBERTH_STARTMENU = Join-Path $env:TWINBERTH_HOME 'Start' }
function Get-LinkArguments($Path) {
    $copy = Join-Path $env:TWINBERTH_HOME 'read.lnk'; Copy-Item -LiteralPath $Path $copy -Force
    (New-Object -ComObject WScript.Shell).CreateShortcut($copy).Arguments
}

Test-That 'update is offered only for a newer main app and a closed instance' {
    Assert-Equal 'ask' (Get-UpdateDecision '1.10.0.0' '1.9.0.0' $false)
    Assert-Equal 'start' (Get-UpdateDecision '1.10.0.0' '1.9.0.0' $true)
    Assert-Equal 'start' (Get-UpdateDecision '1.9.0.0' '1.9.0.0' $false)
    Assert-Equal 'start' (Get-UpdateDecision '1.8.0.0' '1.9.0.0' $false)
    Assert-Equal 'start' (Get-UpdateDecision $null '1.9.0.0' $false)
}
Test-That 'start clears anthropic variables and sets the config folder' {
    $state = New-ShellState
    $saved = $env:ANTHROPIC_BASE_URL; $savedConfig = $env:CLAUDE_CONFIG_DIR
    try {
        $env:ANTHROPIC_BASE_URL = 'http://test.invalid'
        $script:seen = $null
        function Get-SourceApp { $null }
        function Get-RunningProcesses { }
        function Start-InstanceAlias($Alias) { $script:seen = "$Alias|$env:CLAUDE_CONFIG_DIR|$env:ANTHROPIC_BASE_URL" }
        Start-Instance 'Work'
        Assert-Equal "work.exe|$($state.configDir)|" $script:seen
    }
    finally { $env:ANTHROPIC_BASE_URL = $saved; $env:CLAUDE_CONFIG_DIR = $savedConfig }
}
Test-That 'launcher loads the engine copy and survives quotes in the path' {
    $env:TWINBERTH_HOME = Join-Path $env:TWINBERTH_HOME "O'Brien Zoë"
    $path = Write-Launcher (New-ShellState)
    $errors = $null
    $null = [Management.Automation.Language.Parser]::ParseFile($path, [ref]$null, [ref]$errors)
    Assert-Equal 0 @($errors).Count
    Assert-Equal $true ([IO.File]::ReadAllText($path) -match "Start-Instance 'Work'")
}
Test-That 'shortcuts are created and only ours are removed' {
    Set-ShortcutFolders
    try {
        $state = New-ShellState
        New-Shortcuts $state
        $link = Join-Path $env:TWINBERTH_DESKTOP 'İş 仕事.lnk'
        Assert-Equal $true (Test-Path -LiteralPath $link)
        Assert-Equal $true ((Get-LinkArguments $link).Contains('launch.ps1'))
        New-Shortcuts $state
        Remove-Shortcuts $state
        Assert-Equal $false (Test-Path -LiteralPath $link)
        [IO.File]::WriteAllText($link, 'someone else')
        Remove-Shortcuts $state
        Assert-Equal $true (Test-Path -LiteralPath $link)
        $message = ''; try { New-Shortcuts $state } catch { $message = $_.Exception.Message }
        Assert-Equal $true ($message -like 'name_taken*')
    }
    finally { Remove-Item env:TWINBERTH_DESKTOP, env:TWINBERTH_STARTMENU }
}
Test-That 'terminal command passes arguments through and leaves no variable behind' {
    $env:TWINBERTH_HOME = Join-Path $env:TWINBERTH_HOME 'Zoë Müller'
    $state = New-ShellState
    New-TerminalCommand $state
    $bin = Join-Path (Get-ProductRoot) 'bin'
    $stub = Join-Path $env:TWINBERTH_HOME 'stub'
    [IO.Directory]::CreateDirectory($stub) | Out-Null
    [IO.File]::WriteAllText("$stub\claude.cmd", "@echo ARGS=%*`r`n@echo DIR=%CLAUDE_CONFIG_DIR:~-12%`r`n")
    $driver = Join-Path $stub 'driver.cmd'; $after = Join-Path $stub 'after.cmd'
    $work = '"%~dp0..\.twinberth\bin\work.cmd"'
    [IO.File]::WriteAllText($driver, "@echo off`r`n$work `"a b`" `"x&y`" `"100%%`" `"hi!`"`r`n")
    [IO.File]::WriteAllText($after, "@echo off`r`ncall $work >nul`r`necho AFTER=[%CLAUDE_CONFIG_DIR%]`r`n")
    $savedPath = $env:PATH; $savedProfile = $env:USERPROFILE; $savedConfig = $env:CLAUDE_CONFIG_DIR
    try {
        $env:PATH = "$stub;$env:SystemRoot\System32"; $env:USERPROFILE = $env:TWINBERTH_HOME; $env:CLAUDE_CONFIG_DIR = $null
        $out = (& cmd /d /c $driver) -join "`n"
        Assert-Equal "ARGS=`"a b`" `"x&y`" `"100%`" `"hi!`"`nDIR=.claude-work" $out
        Assert-Equal 'AFTER=[]' ((& cmd /d /c $after) -join '')
        $bash = "$env:ProgramFiles\Git\bin\bash.exe"
        if (Test-Path $bash) {
            [IO.File]::WriteAllText("$stub\claude", "#!/bin/sh`nprintf '[%s]' `"`$@`"; echo; basename `"`$CLAUDE_CONFIG_DIR`"`n")
            $env:PATH = "$stub;$savedPath"
            [IO.File]::WriteAllText("$stub\driver.sh", "PATH=`"`$(cygpath -u `"`$1`"):`$PATH`" sh `"`$(cygpath -u `"`$2`")`" `"a b`" `"x&y`" `"100%`" `"hi!`"`n")
            $sh = (& $bash --noprofile "$stub\driver.sh" $stub "$bin\work") -join "`n"
            Assert-Equal "[a b][x&y][100%][hi!]`n.claude-work" $sh
        }
        $env:PATH = "$env:SystemRoot\System32"
        [IO.File]::WriteAllText("$stub\missing.cmd", "@$work 2>nul`r`n")
        $null = & cmd /d /c "$stub\missing.cmd"
        Assert-Equal 9009 $LASTEXITCODE
    }
    catch { throw }
    finally { $env:PATH = $savedPath; $env:USERPROFILE = $savedProfile; $env:CLAUDE_CONFIG_DIR = $savedConfig }
    Remove-TerminalCommand $state
    Assert-Equal $false (Test-Path "$bin\work.cmd")
}
Test-That 'command names that collide are refused' {
    $null = New-ShellState
    Assert-Equal $false (Test-CommandNameFree 'claude')
    Assert-Equal $false (Test-CommandNameFree 'work')
    Assert-Equal $false (Test-CommandNameFree 'powershell')
    Assert-Equal $false (Test-CommandNameFree 'set')
    Assert-Equal $false (Test-CommandNameFree 'a b')
    Assert-Equal $true (Test-CommandNameFree 'twinberth-free-name-x1')
}
Test-That 'path entry is added once, kind kept, and removed' {
    $key = "HKCU:\Software\twinberth-test-$([guid]::NewGuid().ToString('N'))"
    New-Item $key | Out-Null
    try {
        New-ItemProperty $key -Name Path -Value '%SystemRoot%\x;C:\y' -PropertyType ExpandString | Out-Null
        Add-UserPath 'C:\tool\bin' $key; Add-UserPath 'C:\tool\bin\' $key
        $item = Get-Item $key
        Assert-Equal '%SystemRoot%\x;C:\y;C:\tool\bin' $item.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
        Assert-Equal 'ExpandString' "$($item.GetValueKind('Path'))"
        Remove-UserPath 'C:\tool\bin' $key
        Assert-Equal '%SystemRoot%\x;C:\y' (Get-Item $key).GetValue('Path', '', 'DoNotExpandEnvironmentNames')
    }
    finally { Remove-Item $key -Recurse -Force }
}

Test-That 'a refused update is told to the person, and the app still starts' {
    $null = New-ShellState
    $script:told = ''; $script:started = $false
    function Get-SourceApp { @{ version = '2.0.0.0' } }
    function Get-RunningProcesses { }
    function Show-Question { $true }
    function Show-Message($Text) { $script:told = $Text }
    function Update-Instance { New-Result 'low_disk' 'Not enough space.' }
    function Start-InstanceAlias { $script:started = $true }
    $saved = $env:CLAUDE_CONFIG_DIR
    try { Start-Instance 'Work' } finally { $env:CLAUDE_CONFIG_DIR = $saved }
    Assert-Equal $true $script:started
    Assert-Equal $true ($script:told -like '*Not enough space.*')
}

Test-That 'an app that cannot be started says so instead of doing nothing' {
    . $script:Fakes
    $null = New-Work
    function Start-InstanceAlias { throw 'no package identity' }
    $script:told = $null
    function Show-Message($Text) { $script:told = $Text }
    $saved = $env:CLAUDE_CONFIG_DIR
    try { Start-Instance 'Work' } finally { $env:CLAUDE_CONFIG_DIR = $saved }
    Assert-Equal $true ($script:told -match 'could not be started.*no package identity')
    Clear-Env
}

Test-That 'each instance starts with a data folder of its own' {
    . $script:Fakes
    $script:started = @()
    function Start-InstanceAlias($Alias, $DataDir) { $script:started += $DataDir }
    $null = New-Work
    $null = New-Instance @{ name = 'Home'; command = 'twinberth-test-home' }
    Start-Instance 'Work'; Start-Instance 'Home'
    Assert-Equal $false ($script:started[0] -eq $script:started[1])
    Assert-Equal $true ($script:started[0] -like "*\Packages\$(Get-PackageFamily 'Twinberth.Work' 'CN=Twinberth-Work')\LocalCache\Roaming\Claude")
    Clear-Env
}

Test-That 'the main app can be opened too, and never through an instance launcher' {
    . $script:Fakes
    $script:main = 0; $script:opened = 0
    function Start-MainApp { $script:main++ }
    function Start-InstanceAlias($Alias, $DataDir) { $script:opened++ }
    $null = New-Work
    Open-App 'main'
    Open-App 'Work'
    Assert-Equal '1|1' "$($script:main)|$($script:opened)"
    Clear-Env
}

Test-That 'a refused alias is tried again after the package is activated once' {
    $script:calls = @()
    function Start-AliasProcess($Alias, $DataDir) {
        $script:calls += 'alias'
        if ($script:calls.Count -eq 1) { throw 'the process has no package identity' }
    }
    function Start-PackageOnce($Family, $DataDir) {
        $script:calls += "activate $Family"
        $script:primed = $DataDir
        $null = New-Item -ItemType Directory $DataDir
    }
    Start-InstanceAlias 'work.exe' 'C:\data' 'Work_abc' $false
    Assert-Equal 'alias,activate Work_abc,alias' ($script:calls -join ',')
    # The forced close must never touch the signed-in profile.
    Assert-Equal $false ($script:primed -eq 'C:\data')
    Assert-Equal $false (Test-Path -LiteralPath $script:primed)
}

Test-That 'a working alias, or a running app, is never activated' {
    $script:activated = 0
    function Start-PackageOnce($Family, $DataDir) { $script:activated++ }
    function Start-AliasProcess($Alias, $DataDir) { }
    Start-InstanceAlias 'work.exe' 'C:\data' 'Work_abc' $false
    function Start-AliasProcess($Alias, $DataDir) { throw 'refused' }
    $told = try { Start-InstanceAlias 'work.exe' 'C:\data' 'Work_abc' $true; 'no error' } catch { $_.Exception.Message }
    Assert-Equal '0|refused' "$($script:activated)|$told"
}
