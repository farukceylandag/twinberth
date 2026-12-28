# Takes over an instance that was built by hand. Its package data is not touched.
function Import-Instance([string]$AppDir, [string]$ConfigDir) {
    $manifest = Join-Path $AppDir 'AppxManifest.xml'
    if (-not (Test-Path -LiteralPath $manifest)) { return New-Result 'not_adoptable' 'No app manifest in that folder.' }
    $xml = New-Object Xml.XmlDocument; $xml.Load($manifest)
    $identity = $xml.Package.Identity
    $alias = $xml.SelectSingleNode("//*[local-name()='ExecutionAlias']")
    $package = Get-InstancePackage $identity.Name
    # Only a loose (developer mode) registration of this app, never a store or system install.
    $programFiles = $env:ProgramFiles -and $AppDir.StartsWith("$env:ProgramFiles\", [StringComparison]::OrdinalIgnoreCase)
    if ($identity.Name -eq 'Claude' -or $identity.Name -notmatch '^[A-Za-z0-9.-]+$' -or -not $alias -or -not $package -or $programFiles -or
        -not $package.IsDevelopmentMode -or -not (Test-Path -LiteralPath (Join-Path $AppDir 'app\Claude.exe')) -or
        ([string]$package.InstallLocation).TrimEnd('\') -ne $AppDir.TrimEnd('\')) {
        return New-Result 'not_adoptable' 'That folder is not a registered extra instance.'
    }
    $name = [string]$xml.Package.Properties.DisplayName
    $id = ConvertTo-InstanceId $name
    Invoke-Locked $id {
        if (Get-State $id) { return New-Result 'name_taken' "An instance called '$id' already exists." }
        if (-not $ConfigDir) { $ConfigDir = Join-Path (Get-UserHome) ".claude-$($id.ToLowerInvariant())" }
        $state = @{
            id = $id; displayName = $name; packageName = $identity.Name; publisher = $identity.Publisher
            alias = $alias.GetAttribute('Alias'); packageFamily = $package.PackageFamilyName; appDir = $AppDir.TrimEnd('\')
            configDir = $ConfigDir; command = ''; color = ''
            shareHistoryWith = (Get-LinkSource (Join-Path $ConfigDir 'projects')); shareRulesWith = (Get-LinkSource (Join-Path $ConfigDir 'hooks'))
            sourceVersion = $identity.Version; adopted = $true
        }
        Copy-Engine
        Save-State $state
        $kept = @(New-Shortcuts $state -SkipExisting)
        New-Result 'ok' '' @{ id = $id; keptShortcuts = $kept }
    }
}
