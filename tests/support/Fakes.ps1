# Fakes replace everything that would touch Windows packaging. Dot-source inside each test.
$script:Fakes = {
    $script:calls = @(); $script:failRegister = 0; $script:running = $false; $script:sourceVersion = '1.0.0.0'
    $script:source = Join-Path $env:TWINBERTH_HOME 'source'
    [IO.Directory]::CreateDirectory("$script:source\app") | Out-Null
    [IO.Directory]::CreateDirectory("$script:source\AppxMetadata") | Out-Null
    [IO.File]::WriteAllText("$script:source\app\Claude.exe", 'v1')
    [IO.File]::WriteAllText("$script:source\AppxSignature.p7x", 'sig')
    Copy-Item (Join-Path $PSScriptRoot 'fixtures\manifest.xml') "$script:source\AppxManifest.xml"
    $env:TWINBERTH_DESKTOP = Join-Path $env:TWINBERTH_HOME 'Desktop'; $env:TWINBERTH_STARTMENU = Join-Path $env:TWINBERTH_HOME 'Start'
    function Get-SourceApp { if ($script:source) { @{ dir = $script:source; version = $script:sourceVersion } } }
    function Test-SupportedOs { $true }
    function Test-DeveloperMode { $true }
    function Get-FreeDiskGb($Path) { 50 }
    function Get-RunningProcesses($AppDir) { if ($script:running) { 'process' } }
    function Get-InstancePackage($PackageName) { }
    function Register-Instance($ManifestPath) {
        $name = ([xml](Get-Content -LiteralPath $ManifestPath -Raw)).Package.Identity.Name
        $script:calls += "register $name"
        if ($script:failRegister -gt 0) { $script:failRegister--; throw 'boom' }
        @{ packageName = $name; family = "${name}_abc" }
    }
    function Unregister-Instance($PackageName) { $script:calls += "unregister $PackageName" }
    function Add-UserPath($Dir) { $script:calls += 'path-add' }
    function Remove-UserPath($Dir) { $script:calls += 'path-remove' }
}
function New-Work($Extra = @{}) { $options = @{ name = 'Work'; command = 'twinberth-test-work' }; foreach ($k in $Extra.Keys) { $options[$k] = $Extra[$k] }; $r = New-Instance $options; if ($r.code -in 'failed', 'busy', 'register_failed' -and -not $script:failRegister) { Write-Host "create said $($r.code): $($r.message)" }; $r }
function Get-AppText { [IO.File]::ReadAllText((Join-Path (Get-State 'Work').appDir 'app\Claude.exe')) }
function Clear-Env { Remove-Item env:TWINBERTH_DESKTOP, env:TWINBERTH_STARTMENU -ErrorAction SilentlyContinue }
function Get-LinkTarget($Path) { [string]@((Get-Item -LiteralPath $Path -Force).Target)[0] }
