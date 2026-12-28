function New-Instance($Options) {
    $name = ([string]$Options.name).Trim()
    if (-not $name -or $name.Length -gt 64) { return New-Result 'bad_name' 'The name must be 1 to 64 characters.' }
    $id = ConvertTo-InstanceId $name

    Invoke-Locked $id {
        $source = Get-SourceApp
        $refusal = Test-CreateRequest $Options $id $source
        if ($refusal) { return $refusal }

        $state = New-InstanceState $Options $name $id $source
        foreach ($path in @(Get-ShortcutPaths $state)) {
            if (Test-Path -LiteralPath $path) { return New-Result 'name_taken' "A shortcut already exists at $path." }
        }
        Install-Instance $state $source $Options.mcp $Options.iconData
    }
}

# Returns why the request cannot be carried out, or nothing. Changes nothing.
function Test-CreateRequest($Options, [string]$Id, $Source) {
    $refusal = Get-Preflight $Source
    if ($refusal) { return $refusal }
    if ($Options.iconData -and -not (Read-IconData $Options.iconData)) { return New-Result 'bad_icon' 'That file is not a usable picture.' }

    foreach ($kind in 'History', 'Rules') {
        $with = $Options."share${kind}With"
        if (-not $with -or $with -eq 'main') { continue }
        $other = Get-State $with
        if (-not $other -or $other.status -eq 'creating' -or (Get-ShareOwner $with $kind) -eq $Id) {
            return New-Result 'bad_source' "There is no instance called '$with' to share with."
        }
    }
    $wanted = @($Options.mcp | Where-Object { $_ })
    if ($wanted.Count) {
        $known = @(Get-McpServerNames)
        $missing = @($wanted | Where-Object { $known -cnotcontains $_ })
        if ($missing.Count) { return New-Result 'bad_mcp' 'Unknown MCP server.' $missing }
    }
    # 'main' stands for the regular Claude Desktop everywhere an id is asked for.
    if ($Id -eq 'main' -or (Test-Path -LiteralPath (Split-Path (Get-StatePath $Id))) -or (Get-InstancePackage (Get-PackageName $Id))) {
        return New-Result 'name_taken' "An instance called '$Id' already exists."
    }
    if ($Options.command -and -not (Test-CommandNameFree $Options.command)) {
        return New-Result 'command_taken' "The command '$($Options.command)' is not available."
    }
}

function Get-PackageName([string]$Id) { "Twinberth.$Id" }

function New-InstanceState($Options, [string]$Name, [string]$Id, $Source) {
    $lowerId = $Id.ToLowerInvariant()
    @{
        id               = $Id
        displayName      = $Name
        packageName      = Get-PackageName $Id
        publisher        = "CN=Twinberth-$Id"
        alias            = "$lowerId.twinberth.exe"
        packageFamily    = ''
        appDir           = Join-Path (Split-Path (Get-StatePath $Id)) 'app'
        configDir        = Join-Path (Get-UserHome) ".claude-$lowerId"
        command          = [string]$Options.command
        shareHistoryWith = Get-ShareOwner $Options.shareHistoryWith 'History'
        shareRulesWith   = Get-ShareOwner $Options.shareRulesWith 'Rules'
        color            = [string]$Options.color
        sourceVersion    = $Source.version
        adopted          = $false
        status           = 'creating'
    }
}

# Every step after the first write is undone on failure.
function Install-Instance($State, $Source, [string[]]$McpServers, [string]$IconData) {
    $instanceDir = Split-Path (Get-StatePath $State.id)
    $hadConfig = Test-Path -LiteralPath $State.configDir
    $registered = $false
    try {
        Save-State $State   # written first, so an interrupted create stays visible and removable
        Copy-Engine
        if ($IconData) { Save-CustomIcon $State.id (Read-IconData $IconData) }

        $staging = "$($State.appDir).twinberth-staging"
        $unknown = New-StagedCopy $State $Source $staging
        if ($unknown) {
            Remove-TreeSafe $instanceDir
            return New-Result 'unknown_manifest' 'This app version is not supported yet.' $unknown
        }
        Move-Folder $staging $State.appDir

        try { $package = Register-Instance (Join-Path $State.appDir 'AppxManifest.xml') }
        catch {
            Remove-TreeSafe $instanceDir
            return New-Result 'register_failed' $_.Exception.Message
        }
        $registered = $true
        $State.packageFamily = $package.family

        $shared = Initialize-ConfigDirectory $State
        if (-not $hadConfig) { [IO.File]::WriteAllText((Join-Path $State.configDir $script:OwnerMarker), '') }
        if ($McpServers) { Copy-McpServers $McpServers $State.configDir }
        Save-State $State
        Add-EntryPoints $State

        $State.status = ''
        Save-State $State
        New-Result 'ok' '' $shared
    }
    catch {
        $reason = $_.Exception.Message
        if ($registered) { Unregister-Instance $State.packageName $State.appDir }
        Remove-Shortcuts $State
        Remove-TerminalCommand $State
        Remove-TreeSafe $instanceDir
        if (-not $hadConfig) { Remove-TreeSafe $State.configDir }
        New-Result 'failed' $reason
    }
}

# Shortcuts, and the terminal command if the instance has one.
function Add-EntryPoints($State) {
    Save-TintIcon $State   # only now, when the copy it is taken from is the registered one
    if ($State.command) {
        New-TerminalCommand $State
        Add-UserPath (Join-Path (Get-ProductRoot) 'bin')
    }
    $null = New-Shortcuts $State -SkipExisting:([bool]$State.adopted)
    Update-ShellIcons
}
