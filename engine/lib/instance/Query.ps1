function Get-InstanceList {
    $source = Get-SourceApp
    foreach ($state in @(Get-AllStates)) {
        $health = if ($state.status -eq 'creating') { 'unfinished' }
                  elseif (-not (Get-InstancePackage $state.packageName)) { 'unregistered' }
                  elseif (-not (Test-Path -LiteralPath (Join-Path $state.appDir 'AppxManifest.xml'))) { 'files_missing' }
                  else { 'ok' }
        @{
            id = $state.id; displayName = $state.displayName; version = $state.sourceVersion; health = $health; configDir = $state.configDir
            needsUpdate = [bool]($source -and [version]$source.version -gt [version]$state.sourceVersion)
        }
    }
    foreach ($id in @(Get-DamagedIds)) { @{ id = $id; displayName = $id; version = ''; health = 'damaged'; configDir = ''; needsUpdate = $false } }
}

function Get-CheckResult {
    $source = Get-SourceApp
    @{
        sourceVersion = $source.version; developerMode = [bool](Test-DeveloperMode); windows11x64 = [bool](Test-SupportedOs)
        freeDiskGb = Get-FreeDiskGb (Get-UserHome); claudeCli = [bool](Get-Command claude -ErrorAction SilentlyContinue)
    }
}
