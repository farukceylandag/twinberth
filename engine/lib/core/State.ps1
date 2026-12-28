function Get-StatePath([string]$Id) { Join-Path (Get-ProductRoot) "instances\$Id\state.json" }

function Save-State($State) {
    $path = Get-StatePath $State.id
    New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
    $temp = "$path.tmp"
    $bytes = [Text.Encoding]::UTF8.GetBytes(($State | ConvertTo-Json -Depth 10))
    $stream = [IO.File]::Create($temp)
    try { $stream.Write($bytes, 0, $bytes.Length); $stream.Flush($true) } finally { $stream.Dispose() }
    # The previous version stays as .bak, so a damaged file can fall back to it.
    if ([IO.File]::Exists($path)) { [IO.File]::Replace($temp, $path, "$path.bak") } else { [IO.File]::Move($temp, $path) }
}

function Get-State([string]$Id) {
    $path = Get-StatePath $Id
    foreach ($candidate in $path, "$path.bak") {
        if (-not (Test-Path -LiteralPath $candidate)) { continue }
        try {
            $state = [IO.File]::ReadAllText($candidate) | ConvertFrom-Json
            if ($state.id) { return $state }
        }
        catch { }   # damaged file: try the backup
    }
}

function Get-AllStates {
    $dir = Join-Path (Get-ProductRoot) 'instances'
    if (-not (Test-Path -LiteralPath $dir)) { return }
    Get-ChildItem -LiteralPath $dir -Directory | ForEach-Object { Get-State $_.Name } | Where-Object { $_ }
}

function Get-DamagedIds {
    $dir = Join-Path (Get-ProductRoot) 'instances'
    if (-not (Test-Path -LiteralPath $dir)) { return }
    Get-ChildItem -LiteralPath $dir -Directory | Where-Object { (Test-Path -LiteralPath (Get-StatePath $_.Name)) -and -not (Get-State $_.Name) } | ForEach-Object Name
}

# A state is a hashtable while it is being created and an object once it was read from disk.
function Set-StateValue($State, [string]$Name, $Value) {
    if ($State -is [Collections.IDictionary]) { $State[$Name] = $Value }
    else { $State | Add-Member -NotePropertyName $Name -NotePropertyValue $Value -Force }
}
