Test-That 'create builds, registers and records an instance' {
    . $script:Fakes
    $r = New-Work
    Assert-Equal 'ok' $r.code
    $state = Get-State 'Work'
    Assert-Equal 'Twinberth.Work|CN=Twinberth-Work|work.twinberth.exe|1.0.0.0' "$($state.packageName)|$($state.publisher)|$($state.alias)|$($state.sourceVersion)"
    Assert-Equal $false (Test-Path (Join-Path $state.appDir 'AppxSignature.p7x'))
    Assert-Equal $false (Test-Path (Join-Path $state.appDir 'AppxMetadata'))
    Assert-Equal $true (Test-Path (Join-Path (Get-ProductRoot) 'engine\lib\core\State.ps1'))
    Assert-Equal $true (Test-Path (Join-Path (Get-ProductRoot) 'bin\twinberth-test-work.cmd'))
    Assert-Equal 'register Twinberth.Work,path-add' ($script:calls -join ',')
    Assert-Equal 'name_taken' (New-Work).code
    Clear-Env
}
Test-That 'preconditions change nothing' {
    . $script:Fakes
    function Test-DeveloperMode { $false }
    Assert-Equal 'dev_mode_off' (New-Work).code
    function Test-DeveloperMode { $true }
    function Get-FreeDiskGb($Path) { 1 }
    Assert-Equal 'low_disk' (New-Work).code
    function Get-FreeDiskGb($Path) { 50 }
    Assert-Equal 'command_taken' (New-Work @{ command = 'claude' }).code
    $script:source = $null
    Assert-Equal 'no_source' (New-Work).code
    Assert-Equal $false (Test-Path (Get-ProductRoot))
    Assert-Equal 0 $script:calls.Count
    Clear-Env
}
Test-That 'failed register leaves nothing behind' {
    . $script:Fakes
    $script:failRegister = 1
    Assert-Equal 'register_failed' (New-Work @{ shareHistoryWith = 'main' }).code
    Assert-Equal $false (Test-Path (Join-Path (Get-ProductRoot) 'instances\Work'))
    Assert-Equal $false (Test-Path (Join-Path $env:TWINBERTH_HOME '.claude-work'))
    Assert-Equal $false (Test-Path (Join-Path $env:TWINBERTH_DESKTOP 'Work.lnk'))
    Assert-Equal $false (Test-Path (Join-Path (Get-ProductRoot) 'bin\twinberth-test-work.cmd'))
    Clear-Env
}
Test-That 'unknown manifest item stops create' {
    . $script:Fakes
    $path = "$script:source\AppxManifest.xml"
    (Get-Content $path -Raw).Replace('internetClient', 'somethingNew') | Set-Content $path
    $r = New-Work
    Assert-Equal 'unknown_manifest' $r.code
    Assert-Equal 'capability:somethingNew' ($r.detail -join ',')
    Assert-Equal $false (Test-Path (Join-Path (Get-ProductRoot) 'instances\Work'))
    Clear-Env
}
Test-That 'update swaps in the new version and never unregisters' {
    . $script:Fakes
    $null = New-Work
    Assert-Equal 'up_to_date' (Update-Instance 'Work').code
    $script:sourceVersion = '1.1.0.0'; [IO.File]::WriteAllText("$script:source\app\Claude.exe", 'v2')
    Assert-Equal 'ok' (Update-Instance 'Work').code
    Assert-Equal 'v2|1.1.0.0' "$(Get-AppText)|$((Get-State 'Work').sourceVersion)"
    Assert-Equal 0 @($script:calls -like 'unregister*').Count
    Assert-Equal $false (Test-Path "$((Get-State 'Work').appDir).previous")
    Clear-Env
}
Test-That 'failed update keeps the old version registered' {
    . $script:Fakes
    $null = New-Work
    $script:sourceVersion = '1.1.0.0'; [IO.File]::WriteAllText("$script:source\app\Claude.exe", 'v2')
    $script:failRegister = 1
    Assert-Equal 'register_failed' (Update-Instance 'Work').code
    Assert-Equal 'v1|1.0.0.0' "$(Get-AppText)|$((Get-State 'Work').sourceVersion)"
    Assert-Equal 'register Twinberth.Work' $script:calls[-1]
    Assert-Equal 0 @($script:calls -like 'unregister*').Count
    Clear-Env
}
Test-That 'running instance is never updated or removed' {
    . $script:Fakes
    $null = New-Work
    $script:sourceVersion = '1.1.0.0'; $script:running = $true; $before = $script:calls.Count
    Assert-Equal 'running' (Update-Instance 'Work').code
    Assert-Equal 'running' (Repair-Instance 'Work').code
    Assert-Equal 'running' (Remove-Instance 'Work').code
    Assert-Equal $before $script:calls.Count
    Assert-Equal 'v1' (Get-AppText)
    Clear-Env
}
Test-That 'stop between the two renames is recovered by the next call' {
    . $script:Fakes
    $null = New-Work
    $appDir = (Get-State 'Work').appDir
    Rename-Item -LiteralPath $appDir 'app.twinberth-previous'
    Assert-Equal 'up_to_date' (Update-Instance 'Work').code
    Assert-Equal 'v1' (Get-AppText)
    Clear-Env
}
Test-That 'repair rebuilds missing files' {
    . $script:Fakes
    $null = New-Work
    Remove-Item -LiteralPath (Get-State 'Work').appDir -Recurse -Force
    Assert-Equal 'ok' (Repair-Instance 'Work').code
    Assert-Equal 'v1' (Get-AppText)
    Clear-Env
}
Test-That 'updating an adopted instance keeps its identity and alias' {
    . $script:Fakes
    $appDir = Join-Path $env:TWINBERTH_HOME 'hand made\Claude2'
    [IO.Directory]::CreateDirectory("$appDir\app") | Out-Null
    Save-State @{ id = 'Claude2'; displayName = 'Claude 2'; packageName = 'Claude2'; publisher = 'CN=Claude2Local'; alias = 'claude2-desktop.exe'
        packageFamily = 'Claude2_abc'; appDir = $appDir; configDir = (Join-Path $env:TWINBERTH_HOME '.claude-2'); command = ''; shareHistoryWith = ''; shareRulesWith = ''; sourceVersion = '0.9.0.0'; adopted = $true }
    Assert-Equal 'ok' (Update-Instance 'Claude2').code
    $identity = ([xml](Get-Content "$appDir\AppxManifest.xml" -Raw)).Package.Identity
    Assert-Equal 'Claude2|CN=Claude2Local' "$($identity.Name)|$($identity.Publisher)"
    Assert-Equal $true ((Get-Content "$appDir\AppxManifest.xml" -Raw).Contains('claude2-desktop.exe'))
    Clear-Env
}
Test-That 'remove cleans up, keeps history and never touches shared or main data' {
    . $script:Fakes
    $local = $env:LOCALAPPDATA; $env:LOCALAPPDATA = Join-Path $env:TWINBERTH_HOME 'Local'
    try {
        [IO.Directory]::CreateDirectory("$env:LOCALAPPDATA\Claude-Data\Twinberth.Work_abc") | Out-Null
        [IO.Directory]::CreateDirectory("$env:LOCALAPPDATA\Claude-Data\claude_main") | Out-Null
        $null = New-Work @{ shareHistoryWith = 'main' }
        [IO.File]::WriteAllText((Join-Path $env:TWINBERTH_HOME '.claude\projects\chat.jsonl'), 'x')
        Assert-Equal 'ok' (Remove-Instance 'Work').code
        Assert-Equal $true ($script:calls -contains 'unregister Twinberth.Work' -and $script:calls -contains 'path-remove')
        Assert-Equal $false (Test-Path "$env:LOCALAPPDATA\Claude-Data\Twinberth.Work_abc")
        Assert-Equal $true (Test-Path "$env:LOCALAPPDATA\Claude-Data\claude_main")
        Assert-Equal $false (Test-Path (Join-Path (Get-ProductRoot) 'instances\Work'))
        Assert-Equal $true (Test-Path (Join-Path $env:TWINBERTH_HOME '.claude-work'))
        $again = New-Work @{ shareHistoryWith = 'main' }
        Assert-Equal 'ok|' "$($again.code)|$($again.message)"
        Assert-Equal 'ok' (Remove-Instance 'Work' -DeleteConfig).code
        Assert-Equal $false (Test-Path (Join-Path $env:TWINBERTH_HOME '.claude-work'))
        Assert-Equal $true (Test-Path (Join-Path $env:TWINBERTH_HOME '.claude\projects\chat.jsonl'))
    }
    finally { $env:LOCALAPPDATA = $local; Clear-Env }
}
Test-That 'remove never deletes the main config folder or an unrelated data folder' {
    . $script:Fakes
    $null = New-Work
    $state = Get-State 'Work'; $state.configDir = Join-Path $env:TWINBERTH_HOME '.claude'; $state.packageFamily = 'claude_main'; Save-State $state
    [IO.Directory]::CreateDirectory($state.configDir) | Out-Null
    $local = $env:LOCALAPPDATA; $env:LOCALAPPDATA = Join-Path $env:TWINBERTH_HOME 'Local'
    try {
        [IO.Directory]::CreateDirectory("$env:LOCALAPPDATA\Claude-Data\claude_main") | Out-Null
        Assert-Equal 'ok' (Remove-Instance 'Work' -DeleteConfig).code
        Assert-Equal $true (Test-Path (Join-Path $env:TWINBERTH_HOME '.claude'))
        Assert-Equal $true (Test-Path "$env:LOCALAPPDATA\Claude-Data\claude_main")
    }
    finally { $env:LOCALAPPDATA = $local; Clear-Env }
}
Test-That 'the real packaging functions refuse to run under tests and for the main app' {
    $a = ''; try { Register-Instance 'x' } catch { $a = $_.Exception.Message }
    $b = ''; try { Unregister-Instance 'x' } catch { $b = $_.Exception.Message }
    Assert-Equal $true ($a -like '*test*' -and $b -like '*test*')
}

Test-That 'repair succeeds when the rebuilt manifest differs at the same app version' {
    . $script:Fakes
    $null = New-Work
    $state = Get-State 'Work'
    $manifest = Join-Path $state.appDir 'AppxManifest.xml'
    $script:registry[$state.packageName] = @{ Version = '1.2.3.4'; Text = 'an earlier, different manifest' }
    Assert-Equal 'ok' (Repair-Instance 'Work').code
    Assert-Equal '1.2.3.5' ([xml](Get-Content -LiteralPath $manifest -Raw)).Package.Identity.Version
    Assert-Equal '1.0.0.0' (Get-State 'Work').sourceVersion
    Assert-Equal 'ok' (Repair-Instance 'Work').code
    Assert-Equal '1.2.3.6' $script:registry[$state.packageName].Version
    Clear-Env
}
