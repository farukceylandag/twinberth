# One line per operation in engine.log, so a problem can be reported with what really happened.
function Write-EngineLog([string]$Action, [string]$Id, [string]$Code, [string]$Message) {
    $file = Join-Path (Get-ProductRoot) 'engine.log'
    [IO.Directory]::CreateDirectory((Split-Path $file)) | Out-Null
    # Kept small: past 100 KB only the newest lines stay.
    if ((Test-Path -LiteralPath $file) -and (Get-Item -LiteralPath $file).Length -gt 100KB) {
        $newest = @(Get-Content -LiteralPath $file -Tail 500 -Encoding UTF8)
        [IO.File]::WriteAllLines($file, $newest)
        if ((Get-Item -LiteralPath $file).Length -gt 100KB) { [IO.File]::WriteAllText($file, '') }
    }
    $line = "$([DateTime]::UtcNow.ToString('s'))Z $Action $Id $Code $($Message -replace '\s+', ' ')"
    [IO.File]::AppendAllText($file, "$($line.TrimEnd())`r`n")
}
