$script:HistoryFolders = 'projects', 'file-history'
$script:RuleFolders = 'hooks', 'skills', 'agents', 'playbooks', 'plugins'

# A source is '' (own data), 'main' or another instance id. Returns the folder that really owns the data.
function Resolve-ShareSource([string]$Source) {
    if (-not $Source) { return }
    if ($Source -eq 'main') { return Join-Path (Get-UserHome) '.claude' }
    $other = Get-State $Source
    if (-not $other) {
        # Removed, but its folder was kept: links into it stay valid.
        $left = Join-Path (Get-UserHome) ".claude-$($Source.ToLowerInvariant())"
        if (Test-Path -LiteralPath $left) { return $left }
        return
    }
    $other.configDir
}

# Choosing an instance that itself shares from a third one means sharing from that third one. Storing
# the real owner keeps the choice valid when the middle instance is removed.
function Get-ShareOwner([string]$Source, [string]$Kind) {
    if ($Source -and $Source -ne 'main') {
        $further = [string](Get-State $Source)."share${Kind}With"
        if ($further) { return $further }
    }
    $Source
}

# Which source an existing link points at: 'main', an instance id, or ''.
function Get-LinkSource([string]$Link) {
    if (-not (Test-IsLink $Link)) { return '' }
    $folder = (Get-LinkTargetPath $Link)
    $parent = Split-Path $folder
    if ($parent -eq (Join-Path (Get-UserHome) '.claude')) { return 'main' }
    [string](Get-AllStates | Where-Object { $_.configDir -eq $parent } | Select-Object -First 1).id
}

function Initialize-ConfigDirectory($State) {
    $config = $State.configDir
    [IO.Directory]::CreateDirectory($config) | Out-Null
    $result = @{ dropped = @(); skipped = @(); blocked = @() }
    $history = Resolve-ShareSource $State.shareHistoryWith
    $rules = Resolve-ShareSource $State.shareRulesWith
    $managed = @(Join-Path (Get-UserHome) '.claude') + @(Get-AllStates | ForEach-Object { $_.configDir })

    $plan = @($script:HistoryFolders | ForEach-Object { @{ name = $_; source = $history } }) +
            @($script:RuleFolders | ForEach-Object { @{ name = $_; source = $rules } })
    foreach ($item in $plan) {
        $link = Join-Path $config $item.name
        $wanted = if ($item.source) { Join-Path $item.source $item.name }
        # A link this tool made to somewhere else is stale. Links the user made are left alone.
        if (Test-IsLink $link) {
            $target = Get-LinkTargetPath $link
            if ($target -ne $wanted -and @($managed | Where-Object { $target -eq (Join-Path $_ $item.name) }).Count) { $null = Remove-Link $link }
        }
        if ($wanted -and (New-SharedLink $wanted $link) -eq 'blocked') { $result.blocked += $item.name }
    }
    if (-not $rules) { return $result }

    $memory = Join-Path $config 'CLAUDE.md'
    $import = if ($State.shareRulesWith -eq 'main') { '@~/.claude/CLAUDE.md' } else { "@$($rules.Replace('\', '/'))/CLAUDE.md" }
    # Only a file that is nothing but an earlier import line is rewritten.
    if (-not (Test-Path -LiteralPath $memory) -or [IO.File]::ReadAllText($memory) -match '^@[^\r\n]*CLAUDE\.md\s*$') { [IO.File]::WriteAllText($memory, "$import`n") }
    foreach ($file in $script:SettingsFiles) {
        $source = Join-Path $rules $file
        $destination = Join-Path $config $file
        if (-not (Test-Path -LiteralPath $source) -or (Test-Path -LiteralPath $destination)) { continue }
        try { $result.dropped += @(Copy-SafeSettings $source $destination) }
        catch { $result.skipped += $file }
    }
    $result
}
