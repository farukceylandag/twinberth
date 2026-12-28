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
    [IO.File]::WriteAllText($tray, 'original')
    $null = New-Work
    $copy = Join-Path (Get-State 'Work').appDir 'app\resources\Tray-Win32.ico'
    Assert-Equal 'original' ([IO.File]::ReadAllText($copy))
    $script:iconsRefreshed = $false
    Assert-Equal 'ok' (Edit-Instance 'Work' @{ color = '120'; command = 'twinberth-test-work' }).code
    Assert-Equal 8 ([BitConverter]::ToUInt16([IO.File]::ReadAllBytes($copy), 4))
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
