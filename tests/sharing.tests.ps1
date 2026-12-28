function New-TestFile($Path, $Text) {
    [IO.Directory]::CreateDirectory((Split-Path $Path)) | Out-Null
    [IO.File]::WriteAllText($Path, $Text)
}
function New-TestState($History, $Rules) {
    @{ id = 'Work'; configDir = (Join-Path $env:TWINBERTH_HOME '.claude-work'); shareHistoryWith = $(if ($History) { 'main' } else { '' }); shareRulesWith = $(if ($Rules) { 'main' } else { '' }) }
}
function Get-Main($Child) { Join-Path (Join-Path $env:TWINBERTH_HOME '.claude') $Child }

Test-That 'link shares files and removing it leaves the target' {
    $src = Join-Path $env:TWINBERTH_HOME 'src [1] Zoë'; $dst = Join-Path $env:TWINBERTH_HOME 'dst [1]'
    New-TestFile (Join-Path $src 'a.txt') 'x'
    Assert-Equal 'linked' (New-SharedLink $src $dst)
    Assert-Equal 'already' (New-SharedLink $src $dst)
    Assert-Equal $true (Test-Path -LiteralPath (Join-Path $dst 'a.txt'))
    Assert-Equal $true (Remove-Link $dst)
    Assert-Equal $false (Test-Path -LiteralPath $dst)
    Assert-Equal $true (Test-Path -LiteralPath (Join-Path $src 'a.txt'))
}
Test-That 'real folders are never deleted or replaced' {
    $src = Join-Path $env:TWINBERTH_HOME 'src'; $dst = Join-Path $env:TWINBERTH_HOME 'dst'
    New-TestFile (Join-Path $dst 'mine.txt') 'x'
    Assert-Equal 'blocked' (New-SharedLink $src $dst)
    Assert-Equal $false (Remove-Link $dst)
    Assert-Equal $true (Test-Path -LiteralPath (Join-Path $dst 'mine.txt'))
}
Test-That 'empty folder is replaced and a link to elsewhere is blocked' {
    $a = Join-Path $env:TWINBERTH_HOME 'a'; $b = Join-Path $env:TWINBERTH_HOME 'b'; $dst = Join-Path $env:TWINBERTH_HOME 'dst'
    [IO.Directory]::CreateDirectory($dst) | Out-Null
    Assert-Equal 'linked' (New-SharedLink $a $dst)
    Assert-Equal 'blocked' (New-SharedLink $b $dst)
}
Test-That 'history only links history folders' {
    $r = Initialize-ConfigDirectory (New-TestState $true $false)
    $names = (Get-ChildItem -LiteralPath (Join-Path $env:TWINBERTH_HOME '.claude-work') -Force | ForEach-Object Name | Sort-Object) -join ','
    Assert-Equal 'file-history,projects' $names
    Assert-Equal 0 @($r.blocked).Count
}
Test-That 'nothing shared creates an empty config folder' {
    New-TestFile (Get-Main 'settings.json') '{}'
    $null = Initialize-ConfigDirectory (New-TestState $false $false)
    Assert-Equal 0 @(Get-ChildItem -LiteralPath (Join-Path $env:TWINBERTH_HOME '.claude-work') -Force).Count
}
Test-That 'shared settings drop auth keys and env, credentials are never copied' {
    New-TestFile (Get-Main 'settings.json') '{"model":"m","apiKeyHelper":"x","forceLoginOrgUUID":"y","env":{"A":"secret-value"},"permissions":{"allow":["a"]}}'
    New-TestFile (Get-Main '.credentials.json') '{}'
    $r = Initialize-ConfigDirectory (New-TestState $false $true)
    $config = Join-Path $env:TWINBERTH_HOME '.claude-work'
    $copy = [IO.File]::ReadAllText((Join-Path $config 'settings.json'))
    Assert-Equal $false ($copy -match 'secret-value|apiKeyHelper|forceLoginOrgUUID')
    Assert-Equal $true ($copy -match 'permissions')
    Assert-Equal 'apiKeyHelper,env,forceLoginOrgUUID' ((@($r.dropped) | Sort-Object) -join ',')
    Assert-Equal $false (Test-Path (Join-Path $config '.credentials.json'))
    Assert-Equal '@~/.claude/CLAUDE.md' ([IO.File]::ReadAllText((Join-Path $config 'CLAUDE.md')).Trim())
}
Test-That 'invalid settings file is skipped and named, the rest still happens' {
    New-TestFile (Get-Main 'settings.json') '{ not json'
    $r = Initialize-ConfigDirectory (New-TestState $false $true)
    Assert-Equal 'settings.json' (@($r.skipped) -join ',')
    Assert-Equal $true (Test-Path (Join-Path $env:TWINBERTH_HOME '.claude-work\CLAUDE.md'))
}
Test-That 'existing instance files are not overwritten' {
    New-TestFile (Get-Main 'settings.json') '{"model":"main"}'
    $mine = Join-Path $env:TWINBERTH_HOME '.claude-work\settings.json'
    New-TestFile $mine '{"model":"mine"}'
    $null = Initialize-ConfigDirectory (New-TestState $false $true)
    Assert-Equal '{"model":"mine"}' ([IO.File]::ReadAllText($mine))
}
Test-That 'only ticked mcp servers are copied, even with keys differing only by case' {
    New-TestFile (Join-Path $env:TWINBERTH_HOME '.claude.json') '{"projects":{"C:/a":{},"c:/a":{}},"oauthAccount":{"x":1},"mcpServers":{"one":{"command":"c","args":["a"]},"two":{"command":"d"}}}'
    Assert-Equal 'one,two' ((Get-McpServerNames | Sort-Object) -join ',')
    $config = Join-Path $env:TWINBERTH_HOME '.claude-work'
    New-TestFile (Join-Path $config '.claude.json') '{"keep":true}'
    Copy-McpServers @('one') $config
    $text = [IO.File]::ReadAllText((Join-Path $config '.claude.json'))
    Assert-Equal $true ($text -match '"keep"' -and $text -match '"one"')
    Assert-Equal $false ($text -match '"two"|oauthAccount')
}
Test-That 'no mcp file means no names' { Assert-Equal 0 @(Get-McpServerNames).Count }
Test-That 'an unknown MCP server name is refused and nothing is made' {
    . $script:Fakes
    Assert-Equal 'bad_mcp' (New-Instance @{ name = 'Two'; mcp = @('nope') }).code
    Assert-Equal $false (Test-Path (Get-ProductRoot))
    Assert-Equal 'System.String[]' (Get-Command (Join-Path $PSScriptRoot '..\engine\twinberth.ps1')).Parameters['Mcp'].ParameterType.FullName
    Clear-Env
}
Test-That 'applying settings keeps the keys the instance has of its own' {
    [IO.Directory]::CreateDirectory((Join-Path $env:TWINBERTH_HOME '.claude')) | Out-Null
    $config = Join-Path $env:TWINBERTH_HOME '.claude-a'
    [IO.Directory]::CreateDirectory($config) | Out-Null
    [IO.File]::WriteAllText("$env:TWINBERTH_HOME\.claude\settings.json", '{"model":"new","env":{"A":"main"}}')
    [IO.File]::WriteAllText("$config\settings.json", '{"model":"old","env":{"A":"mine"}}')
    $state = @{ configDir = $config; shareRulesWith = 'main' }
    $null = Update-SettingsFromSource $state
    Assert-Equal 0 @(Get-SettingsDiff $state).Count
    $after = Get-Content "$config\settings.json" -Raw | ConvertFrom-Json
    Assert-Equal 'new|mine' "$($after.model)|$($after.env.A)"
}
