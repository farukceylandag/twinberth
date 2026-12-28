Test-That 'turkish name becomes ascii id' { Assert-Equal 'IsHesabi' (ConvertTo-InstanceId 'İş Hesabı') }
Test-That 'id starts with a letter and is capped at 40' {
    Assert-Equal 'App2Work' (ConvertTo-InstanceId '2 Work')
    Assert-Equal 40 (ConvertTo-InstanceId ('a' * 80)).Length
}
Test-That 'one or two letters are padded to a valid id' { Assert-Equal $true ((ConvertTo-InstanceId 'ab').Length -ge 3) }
Test-That 'name without latin letters still yields a valid id' {
    Assert-Equal $true ((ConvertTo-InstanceId '仕事') -cmatch '^App[0-9a-f]{6}$')
}
Test-That 'command name is the lowercase id' { Assert-Equal 'claude2' (ConvertTo-CommandName 'Claude 2') }
Test-That 'state survives a profile with spaces and Turkish letters' {
    $env:TWINBERTH_HOME = Join-Path $env:TWINBERTH_HOME 'Zoë Müller'
    Save-State @{ id = 'Work'; displayName = 'İş' }
    Assert-Equal 'İş' (Get-State 'Work').displayName
}
Test-That 'saving twice keeps one state and lists it once' {
    Save-State @{ id = 'Work'; displayName = 'A' }
    Save-State @{ id = 'Work'; displayName = 'B' }
    Assert-Equal 'B' (Get-State 'Work').displayName
    Assert-Equal 1 @(Get-AllStates).Count
}
Test-That 'missing state is null and no states is empty' {
    Assert-Equal $true ($null -eq (Get-State 'Nope'))
    Assert-Equal 0 @(Get-AllStates).Count
}
Test-That 'a folder held open for a moment is still moved' {
    $from = Join-Path $env:TWINBERTH_HOME 'from'; [IO.Directory]::CreateDirectory($from) | Out-Null
    [IO.File]::WriteAllText("$from\f", 'x')
    $holder = [PowerShell]::Create().AddScript("`$s = [IO.File]::Open('$from\f', 'Open', 'Read', 'None'); Start-Sleep -Milliseconds 1200; `$s.Dispose()")
    $handle = $holder.BeginInvoke(); Start-Sleep -Milliseconds 400
    try { Move-Folder $from "$from-moved"; Assert-Equal $true (Test-Path "$from-moved\f") }
    finally { $holder.EndInvoke($handle); $holder.Dispose() }
}
