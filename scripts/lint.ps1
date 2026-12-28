# Lints the PowerShell, the interface and the desktop shell. -Fix rewrites what can be rewritten.
param([switch]$Fix)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot

if (-not (Get-Module -ListAvailable PSScriptAnalyzer)) {
    Write-Host 'PSScriptAnalyzer is missing: Install-Module PSScriptAnalyzer -Scope CurrentUser'
    exit 1
}
$findings = @(foreach ($folder in 'engine', 'scripts', 'tests') {
    Invoke-ScriptAnalyzer -Path (Join-Path $root $folder) -Recurse -Settings (Join-Path $root 'PSScriptAnalyzerSettings.psd1')
})
if ($findings.Count) {
    $findings | ForEach-Object { Write-Host "$($_.ScriptName):$($_.Line) $($_.RuleName): $($_.Message)" }
    exit 1
}

Set-Location (Join-Path $root 'app')
$tauri = 'src-tauri\Cargo.toml'
$checks = if ($Fix) {
    { npx eslint --fix . }, { npx prettier --write . }, { cargo fmt --manifest-path $tauri }
}
else {
    { npx eslint . }, { npx prettier --check . }, { cargo fmt --manifest-path $tauri --check }
}
foreach ($check in @($checks) + { cargo clippy --locked --all-targets --manifest-path $tauri -- -D warnings }) {
    & $check
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
