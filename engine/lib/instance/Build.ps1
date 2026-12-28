$script:LibDir = Split-Path $PSScriptRoot   # the lib folder itself

function Copy-Engine {
    $source = Split-Path $script:LibDir
    $destination = Join-Path (Get-ProductRoot) 'engine'
    if (Test-SamePath $source $destination) { return }

    # The new files are complete before the installed ones go, and no file of an earlier version stays.
    $lib = Join-Path $destination 'lib'
    Remove-TreeSafe "$lib.new"
    [IO.Directory]::CreateDirectory($destination) | Out-Null
    Copy-Item -LiteralPath (Join-Path $source 'lib') -Destination "$lib.new" -Recurse -Force
    if (-not (Get-ChildItem -LiteralPath "$lib.new" -Filter *.ps1 -Recurse)) { throw 'the engine files could not be copied' }
    Remove-TreeSafe $lib
    Move-Folder "$lib.new" $lib
    $entry = Join-Path $source 'twinberth.ps1'
    if (Test-Path -LiteralPath $entry) { Copy-Item -LiteralPath $entry -Destination $destination -Force }
}

# Windows registers a changed developer mode package only under a higher version than the registered one.
function Get-NextVersion([string]$Version, [string]$Registered) {
    if ([version]$Version -gt [version]$Registered) { return $Version }
    $last = [version]$Registered
    "$($last.Major).$($last.Minor).$($last.Build).$($last.Revision + 1)"
}

# Builds a ready-to-register copy in $Staging. Returns $null, or the unknown manifest items.
function New-StagedCopy($State, $Source, [string]$Staging) {
    Remove-TreeSafe $Staging
    $null = robocopy $Source.dir $Staging /E /XF AppxSignature.p7x AppxBlockMap.xml '[Content_Types].xml' /XD AppxMetadata microsoft.system.package.metadata /R:1 /W:1
    if ($LASTEXITCODE -ge 8) { throw "copying the app failed (robocopy $LASTEXITCODE)" }
    $manifest = Join-Path $Staging 'AppxManifest.xml'
    $xml = New-Object Xml.XmlDocument
    $xml.Load($manifest)
    $unknown = @(Get-UnknownManifestItems $xml)
    if ($unknown.Count) { Remove-TreeSafe $Staging; return $unknown }
    $xml = ConvertTo-InstanceManifest $xml $State.packageName $State.publisher $State.displayName $State.alias
    $registered = Get-InstancePackage $State.packageName
    if ($registered) { $xml.Package.Identity.Version = Get-NextVersion $xml.Package.Identity.Version "$($registered.Version)" }
    $xml.Save($manifest)
    $custom = Get-CustomIconPath $State.id
    if (Test-Path -LiteralPath $custom) { Set-IconImage (Join-Path $Staging 'assets') $custom }
    else { Set-IconColor (Join-Path $Staging 'assets') ([int]("0" + $State.color)) }
    Set-TrayIcon $Staging $State
    # Measured here once: listing must not walk a gigabyte each time.
    Set-StateValue $State 'sizeMb' (Get-FolderMb $Staging)
}
