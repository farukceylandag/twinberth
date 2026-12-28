Test-That 'a third instance can share with the second, a chain resolves to the real owner' {
    . $script:Fakes
    Assert-Equal 'ok' (New-Instance @{ name = 'Two' }).code
    Assert-Equal 'ok' (New-Instance @{ name = 'Three'; shareHistoryWith = 'Two'; shareRulesWith = 'main' }).code
    Assert-Equal "$env:TWINBERTH_HOME\.claude-two\projects" (Get-LinkTarget "$env:TWINBERTH_HOME\.claude-three\projects")
    Assert-Equal "$env:TWINBERTH_HOME\.claude\hooks" (Get-LinkTarget "$env:TWINBERTH_HOME\.claude-three\hooks")
    Assert-Equal 'ok' (New-Instance @{ name = 'Four'; shareHistoryWith = 'Three'; shareRulesWith = 'Three' }).code
    Assert-Equal "$env:TWINBERTH_HOME\.claude-two\projects" (Get-LinkTarget "$env:TWINBERTH_HOME\.claude-four\projects")
    Assert-Equal "$env:TWINBERTH_HOME\.claude\hooks" (Get-LinkTarget "$env:TWINBERTH_HOME\.claude-four\hooks")
    Clear-Env
}
Test-That 'rules from another instance import that instance, not the main one' {
    . $script:Fakes
    $null = New-Instance @{ name = 'Two' }
    [IO.File]::WriteAllText("$env:TWINBERTH_HOME\.claude-two\settings.json", '{"model":"two","env":{"A":"s"}}')
    $null = New-Instance @{ name = 'Three'; shareRulesWith = 'Two' }
    Assert-Equal "@$("$env:TWINBERTH_HOME\.claude-two".Replace('\', '/'))/CLAUDE.md" ([IO.File]::ReadAllText("$env:TWINBERTH_HOME\.claude-three\CLAUDE.md").Trim())
    $copy = [IO.File]::ReadAllText("$env:TWINBERTH_HOME\.claude-three\settings.json")
    Assert-Equal $true ($copy.Contains('two') -and -not $copy.Contains('env'))
    Clear-Env
}
Test-That 'an unknown source is refused and nothing is made' {
    . $script:Fakes
    Assert-Equal 'bad_source' (New-Instance @{ name = 'Two'; shareHistoryWith = 'Nope' }).code
    Assert-Equal 'bad_source' (New-Instance @{ name = 'Two'; shareRulesWith = 'Two' }).code
    Assert-Equal $false (Test-Path (Get-ProductRoot))
    Clear-Env
}
Test-That 'a folder others share from is not deleted, and their links survive a plain remove' {
    . $script:Fakes
    $null = New-Instance @{ name = 'Two' }
    $null = New-Instance @{ name = 'Three'; shareHistoryWith = 'Two' }
    $r = Remove-Instance 'Two' -DeleteConfig
    Assert-Equal 'in_use|Three' "$($r.code)|$($r.detail -join ',')"
    Assert-Equal 'ok' (Remove-Instance 'Two').code
    $null = Initialize-ConfigDirectory (Get-State 'Three')
    Assert-Equal "$env:TWINBERTH_HOME\.claude-two\projects" (Get-LinkTarget "$env:TWINBERTH_HOME\.claude-three\projects")
    Clear-Env
}
Test-That 'changing the source moves the link' {
    Save-State @{ id = 'Two'; configDir = "$env:TWINBERTH_HOME\.claude-two"; shareHistoryWith = '' }
    $state = @{ id = 'Three'; configDir = "$env:TWINBERTH_HOME\.claude-three"; shareHistoryWith = 'main'; shareRulesWith = '' }
    $null = Initialize-ConfigDirectory $state
    $state.shareHistoryWith = 'Two'
    $r = Initialize-ConfigDirectory $state
    Assert-Equal "$env:TWINBERTH_HOME\.claude-two\projects|0" "$(Get-LinkTarget "$($state.configDir)\projects")|$(@($r.blocked).Count)"
}

Test-That 'a chained choice is stored as the real owner, so removing the middle one keeps history' {
    . $script:Fakes
    $null = New-Instance @{ name = 'Two' }
    $null = New-Instance @{ name = 'Three'; shareHistoryWith = 'Two' }
    $null = New-Instance @{ name = 'Four'; shareHistoryWith = 'Three' }
    Assert-Equal 'Two' (Get-State 'Four').shareHistoryWith
    Assert-Equal 'ok' (Remove-Instance 'Three' -DeleteConfig).code
    $null = Initialize-ConfigDirectory (Get-State 'Four')
    Assert-Equal "$env:TWINBERTH_HOME\.claude-two\projects" (Get-LinkTarget "$env:TWINBERTH_HOME\.claude-four\projects")
    Clear-Env
}
Test-That 'an instance can never become its own source through a chain' {
    . $script:Fakes
    $null = New-Instance @{ name = 'Two' }
    $null = New-Instance @{ name = 'Three'; shareHistoryWith = 'Two' }
    $null = Remove-Instance 'Two'
    Assert-Equal 'bad_source' (New-Instance @{ name = 'Two'; shareHistoryWith = 'Three' }).code
    Clear-Env
}
