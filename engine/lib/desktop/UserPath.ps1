function Set-UserPathEntries([string[]]$Entries, [string]$KeyPath, $Kind) {
    Set-ItemProperty -LiteralPath $KeyPath -Name Path -Value ($Entries -join ';') -Type $Kind
    if ($KeyPath -eq 'HKCU:\Environment') {
        # Deleting a variable that does not exist tells running programs that the environment changed.
        [Environment]::SetEnvironmentVariable('TWINBERTH_REFRESH', $null, 'User')
    }
}

function Get-UserPathInfo([string]$KeyPath) {
    $key = Get-Item -LiteralPath $KeyPath
    $exists = $key.GetValueNames() -contains 'Path'
    @{
        entries = @(([string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')).Split(';') | Where-Object { $_ })
        kind = if ($exists) { $key.GetValueKind('Path') } else { [Microsoft.Win32.RegistryValueKind]::ExpandString }
    }
}

function Add-UserPath([string]$Dir, [string]$KeyPath = 'HKCU:\Environment') {
    $info = Get-UserPathInfo $KeyPath
    if (@($info.entries | Where-Object { $_.TrimEnd('\') -eq $Dir.TrimEnd('\') }).Count) { return }
    Set-UserPathEntries (@($info.entries) + $Dir.TrimEnd('\')) $KeyPath $info.kind
}

function Remove-UserPath([string]$Dir, [string]$KeyPath = 'HKCU:\Environment') {
    $info = Get-UserPathInfo $KeyPath
    $rest = @($info.entries | Where-Object { $_.TrimEnd('\') -ne $Dir.TrimEnd('\') })
    if ($rest.Count -ne @($info.entries).Count) { Set-UserPathEntries $rest $KeyPath $info.kind }
}
