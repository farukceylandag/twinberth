function Remove-Instance([string]$Id, [switch]$DeleteConfig) {
    Invoke-Locked $Id {
        $state = Get-State $Id
        if (-not $state) { return New-Result 'not_found' "No instance called '$Id'." }
        if (-not (Test-ValidAppDir $state)) { return New-Result 'damaged' "The saved app folder of '$Id' is not valid." }
        if (Get-RunningProcesses $state.appDir) { return New-Result 'running' 'Quit the app first.' }

        $deleteFolder = $DeleteConfig -and (Test-DeletableConfig $state)
        if ($deleteFolder) {
            $users = @(Get-ConfigUsers $state)
            if ($users.Count) { return New-Result 'in_use' 'Other instances share from this folder. Keep it, or remove them first.' $users }
        }

        Restore-Previous $state
        try { Unregister-Instance $state.packageName $state.appDir }
        catch { return New-Result 'failed' $_.Exception.Message }

        Remove-Shortcuts $state
        Remove-TerminalCommand $state
        Remove-AppFiles $state
        Remove-AppData $state
        if ($deleteFolder) { Remove-TreeSafe $state.configDir }
        Remove-TreeSafe (Split-Path (Get-StatePath $Id))
        if (-not @(Get-AllStates | Where-Object command).Count) { Remove-UserPath (Join-Path (Get-ProductRoot) 'bin') }
        New-Result 'ok'
    }
}

# Who else uses this instance's config folder: ids of instances that share from it, and any other
# config folder on disk with a link into it (made by hand, or left by a removed or damaged instance).
function Get-ConfigUsers($State) {
    $users = @(Get-AllStates | Where-Object {
        $_.id -ne $State.id -and (
            (Resolve-ShareSource $_.shareHistoryWith) -eq $State.configDir -or
            (Resolve-ShareSource $_.shareRulesWith) -eq $State.configDir)
    })
    $users | ForEach-Object { $_.id }

    $counted = @($State.configDir) + @($users | ForEach-Object { $_.configDir })
    foreach ($folder in Get-ChildItem -LiteralPath (Get-UserHome) -Directory -Force -Filter '.claude*') {
        if ($counted -contains $folder.FullName) { continue }
        foreach ($name in $script:HistoryFolders + $script:RuleFolders) {
            $link = Join-Path $folder.FullName $name
            if ((Test-IsLink $link) -and (Split-Path (Get-LinkTargetPath $link)) -eq $State.configDir) { $folder.FullName; break }
        }
    }
}

function Remove-AppFiles($State) {
    if ($State.adopted) { Remove-AdoptedFiles $State } else { Remove-TreeSafe $State.appDir }
    Remove-TreeSafe "$($State.appDir).twinberth-staging"
    Remove-TreeSafe "$($State.appDir).twinberth-previous"
}

# The app may keep data outside its package. Only a folder named after this very package is ever removed.
function Remove-AppData($State) {
    if ($State.packageName -eq 'Claude' -or $State.packageFamily -notlike "$($State.packageName)_*") { return }
    Remove-TreeSafe (Join-Path $env:LOCALAPPDATA "Claude-Data\$($State.packageFamily)")
}

# In a hand-made folder only what belongs to the app is deleted. The folder itself goes only when empty.
function Remove-AdoptedFiles($State) {
    if (-not (Test-Path -LiteralPath $State.appDir)) { return }
    $names = @('AppxManifest.xml', 'app', 'assets', 'resources')
    $source = Get-SourceApp
    if ($source -and (Test-Path -LiteralPath $source.dir)) { $names += @(Get-ChildItem -LiteralPath $source.dir -Force | ForEach-Object Name) }
    foreach ($item in Get-ChildItem -LiteralPath $State.appDir -Force) {
        if ($names -notcontains $item.Name -and $item.Name -notlike 'resources*.pri') { continue }
        if ($item.PSIsContainer) { Remove-TreeSafe $item.FullName } else { Remove-Item -LiteralPath $item.FullName -Force }
    }
    if (-not (Get-ChildItem -LiteralPath $State.appDir -Force | Select-Object -First 1)) { [IO.Directory]::Delete($State.appDir) }
}
