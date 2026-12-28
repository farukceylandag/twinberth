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
    Remove-TreeSafe $previous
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


# Changes the picture of an existing instance; an empty $DataFile brings the original one back.
function Set-InstanceIcon([string]$Id, [string]$DataFile) {
    Invoke-Locked $Id {
        $png = $null
        if ($DataFile) {
            $png = Read-IconData $DataFile
            if (-not $png) { return New-Result 'bad_icon' 'That file is not a usable picture.' }
        }
        $file = Get-CustomIconPath $Id
        $before = if (Test-Path -LiteralPath $file) { [IO.File]::ReadAllBytes($file) }
        if ($png) { Save-CustomIcon $Id $png } else { Remove-CustomIcon $Id }

        $result = $null
        try { $result = Update-InstanceFiles $Id $true }
        finally {
            # A refused or failed rebuild leaves the old picture in force.
            if (-not $result.ok) { if ($before) { Save-CustomIcon $Id $before } else { Remove-CustomIcon $Id } }
        }
        if ($result.ok) { Add-EntryPoints (Get-State $Id) }
        $result
    }
}
