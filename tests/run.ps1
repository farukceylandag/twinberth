# Tiny test runner: no modules needed. Each test gets its own temporary TWINBERTH_HOME.
$ErrorActionPreference = 'Stop'
$script:failed = 0
$script:passed = 0

function Assert-Equal($Expected, $Actual) {
    if ($Expected -cne $Actual) { throw "expected '$Expected', got '$Actual'" }
}

function Test-That([string]$Name, [scriptblock]$Body) {
    $temp = Join-Path ([IO.Path]::GetTempPath()) ('twinberth-test-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory $temp | Out-Null
    $env:TWINBERTH_HOME = $temp
    try { & $Body; $script:passed++ }
    catch { $script:failed++; Write-Host "FAIL $Name : $($_.Exception.Message)" }
    finally {
        # Junctions first, so cleanup never follows a link into its target.
        Get-ChildItem $temp -Recurse -Force -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint } |
            ForEach-Object { [IO.Directory]::Delete($_.FullName) }
        Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item env:TWINBERTH_HOME
    }
}

Get-ChildItem (Join-Path $PSScriptRoot '..\engine\lib') -Filter *.ps1 -Recurse -ErrorAction SilentlyContinue |
    ForEach-Object { . $_.FullName }
Get-ChildItem (Join-Path $PSScriptRoot 'support') -Filter *.ps1 | ForEach-Object { . $_.FullName }
# No test may open a real window on the person's desktop.
function Show-Message($Text, $Title) { $script:told = $Text }
function Show-Question($Text, $Title) { $false }
function Update-ShellIcons { $script:iconsRefreshed = $true }

Get-ChildItem $PSScriptRoot -Filter *.tests.ps1 | ForEach-Object { . $_.FullName }

Write-Host "$script:passed passed, $script:failed failed"
exit ([int]($script:failed -gt 0))
