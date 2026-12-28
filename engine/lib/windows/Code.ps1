# Claude Code is asked about its account; its credential files are never opened here.
function Clear-AnthropicVariables {
    Get-ChildItem env: | Where-Object Name -like 'ANTHROPIC_*' | ForEach-Object { Remove-Item "env:$($_.Name)" }
}

function Test-CodeInstalled { [bool](Get-Command claude -ErrorAction SilentlyContinue) }

function Use-CodeFolder([string]$ConfigDir) {
    Clear-AnthropicVariables
    if ($ConfigDir) { $env:CLAUDE_CONFIG_DIR = $ConfigDir }
    else { Remove-Item env:CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue }   # the main app's own folder
}

function Get-CodeAccount([string]$ConfigDir) {
    Use-CodeFolder $ConfigDir
    # Windows PowerShell turns any line on stderr into an error: a warning must not hide the answer.
    $ErrorActionPreference = 'Continue'
    try { $status = (& claude auth status --json 2>$null) -join "`n" | ConvertFrom-Json } catch { $status = $null }
    @{ loggedIn = [bool]$status.loggedIn; email = [string]$status.email; unknown = -not $status }
}

# Sign-in happens in a window of its own, so the person sees what Claude Code says.
function Start-CodeLogin([string]$ConfigDir) {
    Use-CodeFolder $ConfigDir
    Start-Process (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -ArgumentList '-NoProfile', '-Command', '"claude auth login; Start-Sleep 5"'
}
