$script:OwnerMarker = '.twinberth-owned'

# A config folder is deleted only if this tool created it, for exactly this instance.
function Test-DeletableConfig($State) {
    if ($State.adopted -or -not (Test-SamePath $State.configDir (Join-Path (Get-UserHome) ".claude-$(([string]$State.id).ToLowerInvariant())"))) { return $false }
    Test-Path -LiteralPath (Join-Path $State.configDir $script:OwnerMarker)
}

# state.json is a plain file a person can edit, so the app folder is checked before anything moves or deletes it.
function Test-ValidAppDir($State) {
    if ($State.adopted) { return [bool]($State.appDir -and [IO.Path]::IsPathRooted($State.appDir)) }
    Test-SamePath $State.appDir (Join-Path (Split-Path (Get-StatePath $State.id)) 'app')
}

function Get-Preflight($Source) {
    if (-not (Test-SupportedOs)) { return New-Result 'unsupported_os' 'Windows 11 x64 is required.' }
    if (-not $Source) { return New-Result 'no_source' 'The main Claude desktop app is not installed.' }
    if (-not (Test-DeveloperMode)) { return New-Result 'dev_mode_off' 'Turn on Developer Mode: Settings > System > For developers.' }
    if ((Get-FreeDiskGb (Get-UserHome)) -lt 2) { return New-Result 'low_disk' 'At least 2 GB of free disk space is needed.' }
}
