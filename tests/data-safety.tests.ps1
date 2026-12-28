# One test per review finding. Fakes come from lifecycle.tests.ps1.
function Set-Main($Path, $Text) { [IO.Directory]::CreateDirectory((Split-Path $Path)) | Out-Null; [IO.File]::WriteAllText($Path, $Text) }
function New-Adopted {
    $script:hand = Join-Path $env:TWINBERTH_HOME 'hand\Claude2'
    Set-Main "$script:hand\app\Claude.exe" 'v0'
    Set-Main "$script:hand\AppxManifest.xml" '<Package/>'
    Set-Main "$script:hand\my notes.txt" 'mine'
    Save-State @{ id = 'Claude2'; displayName = 'Claude 2'; packageName = 'Claude2'; publisher = 'CN=Claude2Local'; alias = 'claude2-desktop.exe'
        packageFamily = 'Claude2_abc'; appDir = $script:hand; configDir = (Join-Path $env:TWINBERTH_HOME '.claude-2'); command = ''; shareHistoryWith = ''; shareRulesWith = ''; sourceVersion = '0.9.0.0'; adopted = $true }
}

Test-That 'delete config never reaches a folder the tool did not create' {
    . $script:Fakes
    $main = Join-Path $env:TWINBERTH_HOME '.claude'
    foreach ($bad in ($main.Replace('\', '/')), "$env:TWINBERTH_HOME\.\.claude", "$env:TWINBERTH_HOME\Documents") {
        $null = New-Work
        Set-Main "$main\projects\chat.jsonl" 'x'; Set-Main "$env:TWINBERTH_HOME\Documents\d.txt" 'x'
        $s = Get-State 'Work'; $s.configDir = $bad; Save-State $s
        $null = Remove-Instance 'Work' -DeleteConfig
        Assert-Equal $true ((Test-Path "$main\projects\chat.jsonl") -and (Test-Path "$env:TWINBERTH_HOME\Documents\d.txt"))
    }
    Set-Main "$env:TWINBERTH_HOME\.claude-old\history.txt" 'x'
    $null = New-Instance @{ name = 'Old' }
    $null = Remove-Instance 'Old' -DeleteConfig
    Assert-Equal $true (Test-Path "$env:TWINBERTH_HOME\.claude-old\history.txt")
    Clear-Env
}
Test-That 'an adopted folder keeps files the tool did not put there' {
    . $script:Fakes
    New-Adopted
    Set-Main "$script:hand.previous\p.txt" 'x'; Set-Main "$script:hand.staging\s.txt" 'x'
    Assert-Equal 'ok' (Update-Instance 'Claude2').code
    Assert-Equal $true ((Test-Path "$script:hand\my notes.txt") -and (Test-Path "$script:hand.previous\p.txt") -and (Test-Path "$script:hand.staging\s.txt"))
    Assert-Equal 'ok' (Remove-Instance 'Claude2').code
    Assert-Equal $true (Test-Path "$script:hand\my notes.txt")
    Assert-Equal $false ((Test-Path "$script:hand\app") -or (Test-Path "$script:hand\AppxManifest.xml"))
    Clear-Env
}
Test-That 'an app folder outside the instance is never deleted' {
    . $script:Fakes
    $null = New-Work
    Set-Main "$env:TWINBERTH_HOME\Documents\d.txt" 'x'
    $s = Get-State 'Work'; $s.appDir = "$env:TWINBERTH_HOME\Documents"; Save-State $s
    Assert-Equal 'damaged' (Remove-Instance 'Work').code
    Assert-Equal 'damaged' (Repair-Instance 'Work').code
    Assert-Equal $true (Test-Path "$env:TWINBERTH_HOME\Documents\d.txt")
    Clear-Env
}
Test-That 'a stop after the swap keeps the good version until a register succeeds' {
    . $script:Fakes
    $null = New-Work
    $s = Get-State 'Work'; $app = $s.appDir
    [IO.Directory]::Move($app, "$app.twinberth-previous")
    Set-Main "$app\app\Claude.exe" 'unverified'; Set-Main "$app\AppxManifest.xml" '<Package/>'
    $s | Add-Member -NotePropertyName pending -NotePropertyValue $true -Force; Save-State $s
    $script:sourceVersion = '1.1.0.0'; $script:failRegister = 99
    Assert-Equal 'register_failed' (Update-Instance 'Work').code
    Assert-Equal 'v1' (Get-AppText)
    Clear-Env
}
Test-That 'a broken settings file never puts its content in an error' {
    $secret = 'sk-test-SECRET123'
    Set-Main "$env:TWINBERTH_HOME\.claude\settings.json" "{`"env`":{`"K`":`"$secret`" `"b`":1}}"
    Set-Main "$env:TWINBERTH_HOME\.claude.json" "{`"mcpServers`":{`"a`":{`"env`":`"$secret`" x"
    $config = "$env:TWINBERTH_HOME\.claude-a"; [IO.Directory]::CreateDirectory($config) | Out-Null
    $messages = @()
    try { Update-SettingsFromSource @{ configDir = $config; shareRulesWith = 'main' } | Out-String | ForEach-Object { $messages += $_ } } catch { $messages += $_.Exception.Message }
    try { Get-McpServerNames } catch { $messages += $_.Exception.Message }
    try { Copy-McpServers @('a') $config } catch { $messages += $_.Exception.Message }
    Assert-Equal $false (($messages -join ' ').Contains($secret))
}
Test-That 'turning sharing off removes the old links' {
    $state = @{ configDir = "$env:TWINBERTH_HOME\.claude-a"; shareHistoryWith = 'main'; shareRulesWith = 'main' }
    $null = Initialize-ConfigDirectory $state
    $state.shareHistoryWith = ''; $state.shareRulesWith = ''
    $null = Initialize-ConfigDirectory $state
    Assert-Equal $false ((Test-Path "$($state.configDir)\projects") -or (Test-Path "$($state.configDir)\hooks"))
    Assert-Equal $true (Test-Path "$env:TWINBERTH_HOME\.claude\projects")
}
Test-That 'repair of an adopted instance with a foreign shortcut succeeds' {
    . $script:Fakes
    New-Adopted
    Set-Main "$env:TWINBERTH_DESKTOP\Claude 2.lnk" 'old'
    Assert-Equal 'ok' (Repair-Instance 'Claude2').code
    Assert-Equal 'old' ([IO.File]::ReadAllText("$env:TWINBERTH_DESKTOP\Claude 2.lnk"))
    Clear-Env
}
Test-That 'an interrupted create is visible and removable' {
    . $script:Fakes
    function Register-Instance($ManifestPath) { $s = Get-State 'Work'; $script:during = $s.status; @{ packageName = 'Twinberth.Work'; family = 'Twinberth.Work_abc' } }
    $null = New-Work
    Assert-Equal 'creating' $script:during
    $s = Get-State 'Work'; $s.status = 'creating'; Save-State $s
    Assert-Equal 'unfinished' @(Get-InstanceList)[0].health
    Assert-Equal 'ok' (Remove-Instance 'Work').code
    Clear-Env
}
Test-That 'a failing update neither blocks the start nor leaves staging' {
    . $script:Fakes
    $null = New-Work
    $script:sourceVersion = '1.1.0.0'
    function New-StagedCopy($State, $Source, $Staging) { [IO.Directory]::CreateDirectory($Staging) | Out-Null; throw 'disk full' }
    function Show-Question($Text, $Title) { $true }
    $script:told = ''
    $script:started = $false
    function Start-InstanceAlias($Alias) { $script:started = $true }
    $saved = $env:CLAUDE_CONFIG_DIR
    try { Start-Instance 'Work' } finally { $env:CLAUDE_CONFIG_DIR = $saved }
    Assert-Equal $true $script:started
    Assert-Equal $false (Test-Path "$((Get-State 'Work').appDir).twinberth-staging")
    Clear-Env
}
Test-That 'shortcut content is ascii for any user name' {
    . $script:Fakes
    $env:TWINBERTH_HOME = Join-Path $env:TWINBERTH_HOME ([string][char]0x0418 + [char]0x0432 + ' ' + [char]0x738B)
    $env:TWINBERTH_DESKTOP = Join-Path $env:TWINBERTH_HOME 'Desktop'; $env:TWINBERTH_STARTMENU = Join-Path $env:TWINBERTH_HOME 'Start'
    [IO.Directory]::CreateDirectory($env:TWINBERTH_HOME) | Out-Null
    $state = @{ id = 'Work'; displayName = 'Work'; appDir = "$env:TWINBERTH_HOME\.twinberth\instances\Work\app" }
    New-Shortcuts $state
    $copy = Join-Path ([IO.Path]::GetTempPath()) "twinberth-read-$([guid]::NewGuid().ToString('N')).lnk"
    Copy-Item -LiteralPath "$env:TWINBERTH_DESKTOP\Work.lnk" $copy
    $arguments = (New-Object -ComObject WScript.Shell).CreateShortcut($copy).Arguments
    Remove-Item $copy
    Assert-Equal $true ($arguments.Contains('.twinberth\instances\Work\launch.ps1') -and $arguments -cmatch '^[\x20-\x7E]+$')
    New-Shortcuts $state
    Remove-Shortcuts $state
    Assert-Equal $false (Test-Path -LiteralPath "$env:TWINBERTH_DESKTOP\Work.lnk")
    Clear-Env
}
Test-That 'a damaged state file does not break the other instances' {
    Save-State @{ id = 'Good'; displayName = 'G'; command = 'g'; packageName = 'x'; appDir = 'x'; sourceVersion = '1.0' }
    Set-Main (Get-StatePath 'Bad') "$([string][char]0)$([string][char]0)"
    Assert-Equal 'Good' (@(Get-AllStates) | ForEach-Object { $_.id })
    function Get-InstancePackage($n) { }
    function Get-SourceApp { }
    Assert-Equal 'damaged' (@(Get-InstanceList) | Where-Object { $_.id -eq 'Bad' }).health
    Save-State @{ id = 'Good'; displayName = 'G2' }
    [IO.File]::WriteAllText((Get-StatePath 'Good'), '')
    Assert-Equal 'G' (Get-State 'Good').displayName
}
Test-That 'adopt refuses another application' {
    . $script:Fakes
    $other = "$env:TWINBERTH_HOME\other"; Set-Main "$other\AppxManifest.xml" '<Package><Identity Name="Some.Tool" Publisher="CN=x" Version="1.0.0.0"/><Properties><DisplayName>Tool</DisplayName></Properties><ExecutionAlias Alias="t.exe"/></Package>'
    function Get-InstancePackage($n) { @{ PackageFamilyName = 'f'; InstallLocation = $other; IsDevelopmentMode = $true } }
    Assert-Equal 'not_adoptable' (Import-Instance $other '').code
    Set-Main "$other\app\Claude.exe" 'x'
    function Get-InstancePackage($n) { @{ PackageFamilyName = 'f'; InstallLocation = $other; IsDevelopmentMode = $false } }
    Assert-Equal 'not_adoptable' (Import-Instance $other '').code
    Clear-Env
}
Test-That 'wildcards are refused as package names' {
    foreach ($bad in '*', 'Claude*', 'Claude', '') {
        $message = ''; try { Unregister-Instance $bad 'x' } catch { $message = $_.Exception.Message }
        Assert-Equal $true ($message -like '*invalid package name*')
    }
}
Test-That 'more auth helpers are dropped and the command clears anthropic variables' {
    Set-Main "$env:TWINBERTH_HOME\s.json" '{"gcpAuthRefresh":"a","otelHeadersHelper":"b","model":"m"}'
    $dropped = @(Copy-SafeSettings "$env:TWINBERTH_HOME\s.json" "$env:TWINBERTH_HOME\t.json")
    Assert-Equal 'gcpAuthRefresh,otelHeadersHelper' (($dropped | Sort-Object) -join ',')
    New-TerminalCommand @{ command = 'w'; configDir = "$env:TWINBERTH_HOME\.claude-w" }
    Set-Main "$env:TWINBERTH_HOME\stub\claude.cmd" "@echo KEY=[%ANTHROPIC_API_KEY%]`r`n"
    $savedPath = $env:PATH; $savedKey = $env:ANTHROPIC_API_KEY
    try {
        $env:PATH = "$env:TWINBERTH_HOME\stub;$env:SystemRoot\System32"; $env:ANTHROPIC_API_KEY = 'test-value'
        Assert-Equal 'KEY=[]' ((& cmd /d /c (Join-Path (Get-ProductRoot) 'bin\w.cmd')) -join '')
    }
    finally { $env:PATH = $savedPath; $env:ANTHROPIC_API_KEY = $savedKey }
}
Test-That 'a folder linked into from any config folder on disk is not deleted' {
    . $script:Fakes
    $null = New-Instance @{ name = 'Two' }
    [IO.Directory]::CreateDirectory("$env:TWINBERTH_HOME\.claude-two\skills") | Out-Null
    $null = New-SharedLink "$env:TWINBERTH_HOME\.claude-two\skills" "$env:TWINBERTH_HOME\.claude-byhand\skills"
    $r = Remove-Instance 'Two' -DeleteConfig
    Assert-Equal "in_use|$env:TWINBERTH_HOME\.claude-byhand" "$($r.code)|$($r.detail -join ',')"
    Clear-Env
}
Test-That 'a broken user config file does not stop a create that copies no MCP server' {
    . $script:Fakes
    [IO.File]::WriteAllText("$env:TWINBERTH_HOME\.claude.json", '{ half')
    Assert-Equal 'ok' (New-Instance @{ name = 'Two'; mcp = @() }).code
    Clear-Env
}
Test-That 'a stop before the user files moved back does not lose them' {
    . $script:Fakes
    New-Adopted
    [IO.Directory]::CreateDirectory("$script:hand.twinberth-previous") | Out-Null
    [IO.File]::WriteAllText("$script:hand.twinberth-previous\left behind.txt", 'mine')
    Assert-Equal 'ok' (Update-Instance 'Claude2').code
    Assert-Equal $true (Test-Path "$script:hand\left behind.txt")
    Clear-Env
}
