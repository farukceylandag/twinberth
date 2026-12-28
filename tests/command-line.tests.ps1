$script:Entry = Join-Path $PSScriptRoot '..\engine\twinberth.ps1'
function Invoke-Engine([string[]]$Arguments) {
    $out = & (Get-Process -Id $PID).Path -NoProfile -ExecutionPolicy Bypass -File $script:Entry @Arguments
    @{ code = $LASTEXITCODE; json = (($out -join "`n") | ConvertFrom-Json) }
}
$script:CliFakes = {
    $env:TWINBERTH_DESKTOP = Join-Path $env:TWINBERTH_HOME 'Desktop'; $env:TWINBERTH_STARTMENU = Join-Path $env:TWINBERTH_HOME 'Start'
    $script:app = Join-Path $env:TWINBERTH_HOME 'hand made'
    [IO.Directory]::CreateDirectory("$script:app\app") | Out-Null
    $xml = New-Object Xml.XmlDocument; $xml.Load((Join-Path $PSScriptRoot 'support\fixtures\manifest.xml'))
    (ConvertTo-InstanceManifest $xml 'Claude2' 'CN=Claude2Local' 'Claude 2' 'claude2-desktop.exe').Save("$script:app\AppxManifest.xml")
    [IO.File]::WriteAllText("$script:app\app\Claude.exe", 'x')
    function Get-InstancePackage($PackageName) { if ($PackageName -eq 'Claude2') { @{ PackageFamilyName = 'Claude2_abc'; InstallLocation = $script:app; IsDevelopmentMode = $true } } }
    function Get-SourceApp { @{ dir = 'x'; version = '9.0.0.0' } }
}

Test-That 'every call prints one json object, also on bad input' {
    $r = Invoke-Engine @('list')
    Assert-Equal '0|True|ok|0' "$($r.code)|$($r.json.ok)|$($r.json.code)|$(@($r.json.data).Count)"
    Assert-Equal '1|bad_action' "$((Invoke-Engine @('nonsense')).code)|$((Invoke-Engine @('nonsense')).json.code)"
    Assert-Equal 'bad_arguments' (Invoke-Engine @('list', '-Bogus', 'x')).json.code
    Assert-Equal 'not_found' (Invoke-Engine @('remove', '-Id', 'Nope')).json.code
    Assert-Equal 'bad_arguments' (Invoke-Engine @('remove', '-Id', '..\..\x')).json.code
    $c = (Invoke-Engine @('check')).json.data
    Assert-Equal $true ($null -ne $c.developerMode -and $null -ne $c.freeDiskGb -and $null -ne $c.claudeCli)
}
Test-That 'adopt takes over a hand made instance without touching its foreign shortcut' {
    . $script:CliFakes
    try {
        $config = Join-Path $env:TWINBERTH_HOME '.claude-2'
        $null = New-SharedLink (Join-Path $env:TWINBERTH_HOME '.claude\projects') (Join-Path $config 'projects')
        [IO.Directory]::CreateDirectory($env:TWINBERTH_DESKTOP) | Out-Null
        [IO.File]::WriteAllText("$env:TWINBERTH_DESKTOP\Claude 2.lnk", 'old')
        $r = Import-Instance $script:app $config
        Assert-Equal 'ok' $r.code
        $s = Get-State 'Claude2'
        Assert-Equal "Claude2|CN=Claude2Local|claude2-desktop.exe|Claude2_abc|1.2.3.4|main||True" "$($s.packageName)|$($s.publisher)|$($s.alias)|$($s.packageFamily)|$($s.sourceVersion)|$($s.shareHistoryWith)|$($s.shareRulesWith)|$($s.adopted)"
        Assert-Equal 'old' ([IO.File]::ReadAllText("$env:TWINBERTH_DESKTOP\Claude 2.lnk"))
        Assert-Equal $true (Test-Path "$env:TWINBERTH_STARTMENU\Claude 2.lnk")
        Assert-Equal 'name_taken' (Import-Instance $script:app $config).code
    }
    finally { Remove-Item env:TWINBERTH_DESKTOP, env:TWINBERTH_STARTMENU }
}
Test-That 'adopt refuses the main app and unregistered folders' {
    . $script:CliFakes
    function Get-InstancePackage($PackageName) { @{ PackageFamilyName = 'x'; InstallLocation = 'C:\elsewhere' } }
    Assert-Equal 'not_adoptable' (Import-Instance $script:app '').code
    (Get-Content "$script:app\AppxManifest.xml" -Raw).Replace('Name="Claude2"', 'Name="Claude"') | Set-Content "$script:app\AppxManifest.xml"
    function Get-InstancePackage($PackageName) { @{ PackageFamilyName = 'x'; InstallLocation = $script:app } }
    Assert-Equal 'not_adoptable' (Import-Instance $script:app '').code
}
Test-That 'list reports health and pending updates' {
    . $script:CliFakes
    Save-State @{ id = 'A'; displayName = 'A'; packageName = 'Claude2'; appDir = $script:app; sourceVersion = '1.0.0.0'; configDir = 'c' }
    Save-State @{ id = 'B'; displayName = 'B'; packageName = 'Gone'; appDir = $script:app; sourceVersion = '9.0.0.0'; configDir = 'c' }
    Save-State @{ id = 'C'; displayName = 'C'; packageName = 'Claude2'; appDir = (Join-Path $env:TWINBERTH_HOME 'none'); sourceVersion = '9.0.0.0'; configDir = 'c' }
    $list = @(Get-InstanceList)
    Assert-Equal 'ok,unregistered,files_missing' (($list | ForEach-Object { $_.health }) -join ',')
    Assert-Equal 'True,False,False' (($list | ForEach-Object { $_.needsUpdate }) -join ',')
}
Test-That 'open is an action that needs a known instance' {
    Assert-Equal 'not_found' (Invoke-Engine @('open', '-Id', 'Nope')).json.code
    Assert-Equal 'bad_arguments' (Invoke-Engine @('open', '-Id', '..\x')).json.code
}
Test-That 'list tells what the app shows about each instance' {
    . $script:CliFakes
    Save-State @{ id = 'A'; displayName = 'A'; packageName = 'Claude2'; appDir = $script:app; sourceVersion = '9.0.0.0'; configDir = 'c'; command = 'aa'; color = '200'; shareHistoryWith = 'main'; shareRulesWith = ''; adopted = $true }
    $a = @(Get-InstanceList)[0]
    Assert-Equal 'aa|200|main||True' "$($a.command)|$($a.color)|$($a.shareHistoryWith)|$($a.shareRulesWith)|$($a.adopted)"
}
Test-That 'a second operation on a locked instance reports busy' {
    $held = Join-Path $env:TWINBERTH_HOME 'held'
    $holder = [PowerShell]::Create().AddScript("`$m = New-Object Threading.Mutex(`$false, 'Local\twinberth'); `$null = `$m.WaitOne(0); [IO.File]::WriteAllText('$held', ''); Start-Sleep -Seconds 4; `$m.ReleaseMutex()")
    $handle = $holder.BeginInvoke()
    while (-not (Test-Path -LiteralPath $held) -and -not $handle.IsCompleted) { Start-Sleep -Milliseconds 50 }
    try { Assert-Equal 'busy' (Invoke-Locked 'LockMe' { New-Result 'ok' }).code }
    finally { $holder.EndInvoke($handle); $holder.Dispose() }
}
Test-That 'settings diff names changed keys and apply keeps a backup' {
    [IO.Directory]::CreateDirectory((Join-Path $env:TWINBERTH_HOME '.claude')) | Out-Null
    $config = Join-Path $env:TWINBERTH_HOME '.claude-a'
    [IO.Directory]::CreateDirectory($config) | Out-Null
    [IO.File]::WriteAllText("$env:TWINBERTH_HOME\.claude\settings.json", '{"model":"new","env":{"A":"s"},"same":1}')
    [IO.File]::WriteAllText("$config\settings.json", '{"model":"old","mine":2,"same":1}')
    $state = @{ configDir = $config; shareRulesWith = 'main' }
    Assert-Equal 'settings.json:mine,settings.json:model' ((@(Get-SettingsDiff $state) | Sort-Object) -join ',')
    $null = Update-SettingsFromSource $state
    Assert-Equal 0 @(Get-SettingsDiff $state).Count
    Assert-Equal $true ([IO.File]::ReadAllText("$config\settings.json.bak").Contains('old'))
}
Test-That 'recoloured icon keeps size and transparency' {
    Add-Type -AssemblyName System.Drawing
    $dir = Join-Path $env:TWINBERTH_HOME 'assets'; [IO.Directory]::CreateDirectory($dir) | Out-Null
    $b = New-Object Drawing.Bitmap 4, 3
    $b.SetPixel(1, 1, [Drawing.Color]::FromArgb(255, 200, 60, 40)); $b.Save("$dir\a.png"); $b.Dispose()
    Set-IconColor $dir 180
    $c = New-Object Drawing.Bitmap "$dir\a.png"
    try {
        Assert-Equal '4x3|0' "$($c.Width)x$($c.Height)|$($c.GetPixel(0,0).A)"
        $p = $c.GetPixel(1, 1)
        Assert-Equal $true ($p.A -eq 255 -and $p.B -gt $p.R)
    }
    finally { $c.Dispose() }
}
