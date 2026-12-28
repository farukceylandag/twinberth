# Runs every check CI runs. Stops at the first failure and returns its exit code.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot

function Invoke-Check([string]$Name, [scriptblock]$Command) {
    Write-Host "== $Name"
    & $Command
    if ($LASTEXITCODE) { Write-Host "FAILED: $Name"; exit $LASTEXITCODE }
}

Set-Location $root
Invoke-Check 'Engine, Windows PowerShell 5.1' { powershell -NoProfile -ExecutionPolicy Bypass -File tests\run.ps1 }
Invoke-Check 'Engine, PowerShell 7' { pwsh -NoProfile -File tests\run.ps1 }
Set-Location (Join-Path $root 'app')
Invoke-Check 'Install interface tools' { npm ci }
Invoke-Check 'Interface tests' { npm test }
Invoke-Check 'Styles build' { npm run css }
Invoke-Check 'Desktop shell tests' { cargo test --locked --manifest-path src-tauri\Cargo.toml }
Invoke-Check 'Lint' { pwsh -NoProfile -File (Join-Path $PSScriptRoot 'lint.ps1') }
Write-Host 'All checks passed.'
