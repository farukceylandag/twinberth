# The picture an app folder already carries, as a data URI. Read at run time; nothing is shipped.
function Get-AppIcon([string]$AppDir, [string]$Path = 'assets\Square44x44Logo.targetsize-96.png', [string]$Type = 'png') {
    $file = if ($AppDir) { Join-Path $AppDir $Path }
    if (-not $file -or -not (Test-Path -LiteralPath $file)) { return '' }
    "data:image/$Type;base64," + [Convert]::ToBase64String([IO.File]::ReadAllBytes($file))
}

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
            sizeMb = [int]$state.sizeMb; customIcon = [bool](Test-Path -LiteralPath (Get-CustomIconPath $state.id))
            icon = Get-AppIcon $state.appDir; command = [string]$state.command; color = [string]$state.color; adopted = [bool]$state.adopted
            shareHistoryWith = [string]$state.shareHistoryWith; shareRulesWith = [string]$state.shareRulesWith
        }
    }
    foreach ($id in @(Get-DamagedIds)) { @{ id = $id; displayName = $id; version = ''; health = 'damaged'; configDir = ''; needsUpdate = $false; icon = ''; sizeMb = 0; customIcon = $false
        command = ''; color = ''; adopted = $false; shareHistoryWith = ''; shareRulesWith = '' } }
}

function Get-CheckResult {
    $source = Get-SourceApp
    @{
        icon = Get-AppIcon $source.dir
        codeIcon = Get-AppIcon $source.dir 'app\resources\JumpList-Code-Dark.ico' 'x-icon'
        chatIcon = Get-AppIcon $source.dir 'app\resources\JumpList-Chat-Dark.ico' 'x-icon'
        sourceVersion = $source.version; developerMode = [bool](Test-DeveloperMode); windows11x64 = [bool](Test-SupportedOs)
        freeDiskGb = Get-FreeDiskGb (Get-UserHome); claudeCli = [bool](Get-Command claude -ErrorAction SilentlyContinue)
    }
}
