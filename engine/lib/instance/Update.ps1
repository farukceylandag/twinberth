function Update-Instance([string]$Id) { Invoke-Locked $Id { Update-InstanceFiles $Id $false } }

function Repair-Instance([string]$Id) {
    Invoke-Locked $Id {
        $result = Update-InstanceFiles $Id $true
        if (-not $result.ok) { return $result }
        $state = Get-State $Id
        $result.detail = Initialize-ConfigDirectory $state
        Add-EntryPoints $state
        $result
    }
}

# Rebuilds the app copy from the main app. Without -Force only a newer main app does anything.
function Update-InstanceFiles([string]$Id, [bool]$Force) {
    $state = Get-State $Id
    if (-not $state) { return New-Result 'not_found' "No instance called '$Id'." }
    if (-not (Test-ValidAppDir $state)) { return New-Result 'damaged' "The saved app folder of '$Id' is not valid." }
    if ($state.status -eq 'creating') { return New-Result 'unfinished' "Creating '$Id' was interrupted. Remove it and create it again." }
    Restore-Previous $state

    $source = Get-SourceApp
    if (-not $Force) {
        if (-not $source) { return New-Result 'no_source' 'The main Claude Desktop app is not installed.' }
        $intact = Test-Path -LiteralPath (Join-Path $state.appDir 'AppxManifest.xml')
        if ([version]$source.version -le [version]$state.sourceVersion -and ($intact -or $state.adopted)) { return New-Result 'up_to_date' }
    }

    $staging = "$($state.appDir).twinberth-staging"
    Remove-TreeSafe $staging   # a leftover would count against the free space
    $refusal = Get-Preflight $source
    if ($refusal) { return $refusal }
    if (Get-RunningProcesses $state.appDir) { return New-Result 'running' 'Quit the app first.' }
    if ($state.pending -and (Test-Path -LiteralPath "$($state.appDir).twinberth-previous")) {
        return New-Result 'running' 'The last update is not undone yet. Quit the app first.'
    }

    try {
        Copy-Engine
        $unknown = New-StagedCopy $state $source $staging
        if ($unknown) { return New-Result 'unknown_manifest' 'This app version is not supported yet.' $unknown }
        Switch-AppFiles $state $source $staging
    }
    finally { Remove-TreeSafe $staging }
}

# Puts the staged copy in place. The old one is kept until Windows has accepted the new one.
function Switch-AppFiles($State, $Source, [string]$Staging) {
    $previous = "$($State.appDir).twinberth-previous"
    Remove-TreeSafe $previous
    if (Test-Path -LiteralPath $State.appDir) {
        Set-PendingFlag $State $true
        try { Move-Folder $State.appDir $previous }
        catch {
            Set-PendingFlag $State $false
            return New-Result 'running' 'The app files are in use. Quit the app first.'
        }
    }
    Move-Folder $Staging $State.appDir

    try { $package = Register-Instance (Join-Path $State.appDir 'AppxManifest.xml') }
    catch {
        $reason = $_.Exception.Message
        if (Test-Path -LiteralPath $previous) {
            Remove-TreeSafe $State.appDir
            Move-Folder $previous $State.appDir
            Set-PendingFlag $State $false
            try { $null = Register-Instance (Join-Path $State.appDir 'AppxManifest.xml') }
            catch { $reason = "$reason; restoring also failed: $($_.Exception.Message)" }
        }
        return New-Result 'register_failed' $reason
    }

    $State.packageFamily = $package.family
    $State.sourceVersion = $Source.version
    Set-PendingFlag $State $false
    Move-UserFiles $State
    # The new copy is already registered: a held file must not turn that into a failure. The next run removes it.
    try { Remove-TreeSafe $previous } catch { }
    New-Result 'ok'
}

# "pending" means the folder now in place was never registered successfully: the previous one is the good copy.
function Set-PendingFlag($State, [bool]$Pending) {
    Set-StateValue $State 'pending' $Pending
    Save-State $State
}

# Cleans up after an update that was interrupted by a crash or a shutdown.
function Restore-Previous($State) {
    $previous = "$($State.appDir).twinberth-previous"
    if (-not (Test-Path -LiteralPath $previous)) { return }
    $present = Test-Path -LiteralPath $State.appDir
    if ($present -and -not $State.pending) {
        Move-UserFiles $State
        Remove-TreeSafe $previous
        return
    }
    if ($present -and (Get-RunningProcesses $State.appDir)) { return }

    Remove-TreeSafe $State.appDir
    Move-Folder $previous $State.appDir
    Set-PendingFlag $State $false
    try { $null = Register-Instance (Join-Path $State.appDir 'AppxManifest.xml') } catch { }
}

# An adopted folder may hold files of the user's own: they move into the new copy instead of being deleted.
function Move-UserFiles($State) {
    $previous = "$($State.appDir).twinberth-previous"
    if (-not $State.adopted -or -not (Test-Path -LiteralPath $previous)) { return }
    foreach ($item in Get-ChildItem -LiteralPath $previous -Force) {
        $target = Join-Path $State.appDir $item.Name
        if (-not (Test-Path -LiteralPath $target)) { Move-Item -LiteralPath $item.FullName -Destination $target }
    }
}


# Changes how an instance looks and how it is called from a terminal.
# $Changes: color and command are the wanted values; iconData is absent to keep the picture,
# '' for the original icon, or a file holding the new one.
function Edit-Instance([string]$Id, $Changes) {
    Invoke-Locked $Id {
        $state = Get-State $Id
        if (-not $state) { return New-Result 'not_found' "No instance called '$Id'." }
        if ($state.status -eq 'creating') { return New-Result 'unfinished' "Creating '$Id' was interrupted. Remove it and create it again." }
        $command = [string]$Changes.command
        if ($command -and $command -cne [string]$state.command -and -not (Test-CommandNameFree $command)) {
            return New-Result 'command_taken' "The command '$command' is not available."
        }
        $png = $null
        if ($Changes.iconData) {
            $png = Read-IconData $Changes.iconData
            if (-not $png) { return New-Result 'bad_icon' 'That file is not a usable picture.' }
        }

        $result = Set-InstanceLook $state ([string]$Changes.color) ($null -ne $Changes.iconData) $png
        if (-not $result.ok) { return $result }

        $state = Get-State $Id
        $old = [string]$state.command
        if ($command -cne $old) {
            Set-StateValue $state 'command' $command
            Save-State $state
        }
        # The new command is written first and only then does the old one go, before anything else can fail.
        if ($command -cne $old) {
            if ($command) { New-TerminalCommand $state }
            Remove-TerminalCommand @{ command = $old }
        }
        Add-EntryPoints $state
        $result
    }
}

# Saves colour and picture and rebuilds only when the icon really changes. A refused or failed rebuild
# leaves the old ones in force.
function Set-InstanceLook($State, [string]$Color, [bool]$NewPicture, [byte[]]$Png) {
    $id = $State.id
    $file = Get-CustomIconPath $id
    $before = if (Test-Path -LiteralPath $file) { [IO.File]::ReadAllBytes($file) }
    $oldColor = [string]$State.color
    $pictureChanges = $NewPicture -and ($Png -or $before)
    # A chosen picture has its own colours, so the colour alone then changes nothing on screen.
    $keepsPicture = $Png -or ($before -and -not $NewPicture)
    $colorShows = [int]"0$Color" -ne [int]"0$oldColor" -and -not $keepsPicture

    $interrupted = [bool]$State.lookPending
    Set-StateValue $State 'color' $Color
    Save-State $State
    if (-not ($pictureChanges -or $colorShows -or $interrupted)) { return New-Result 'ok' }
    # Stays set if the PC goes off in the middle, so the next edit rebuilds although nothing looks new.
    Set-StateValue $State 'lookPending' $true
    Save-State $State

    $result = $null
    try {
        if ($NewPicture) { if ($Png) { Save-CustomIcon $id $Png } else { Remove-CustomIcon $id } }
        $result = Update-InstanceFiles $id $true
    }
    finally {
        $current = Get-State $id
        Set-StateValue $current 'lookPending' (-not $result.ok -and $interrupted)
        if (-not $result.ok) { Set-StateValue $current 'color' $oldColor }
        Save-State $current
        if (-not $result.ok) { if ($before) { Save-CustomIcon $id $before } else { Remove-CustomIcon $id } }
    }
    $result
}
