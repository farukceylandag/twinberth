function New-Result([string]$Code, [string]$Message = '', $Detail = $null, [bool]$Ok = ($Code -in 'ok', 'up_to_date')) {
    @{ ok = $Ok; code = $Code; message = $Message; detail = $Detail }
}

function Invoke-Locked([string]$Id, [scriptblock]$Body) {
    $mutex = New-Object Threading.Mutex($false, "Local\$script:ProductName")
    try { $owned = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owned = $true }
    if (-not $owned) { $mutex.Dispose(); return New-Result 'busy' 'Another operation is running for this instance.' }
    try { & $Body } finally { $mutex.ReleaseMutex(); $mutex.Dispose() }
}
