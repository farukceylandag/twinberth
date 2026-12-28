function Get-SourceApp {
    $package = Get-AppxPackage -Name Claude | Sort-Object { [version]$_.Version } | Select-Object -Last 1
    if ($package) { @{ dir = $package.InstallLocation; version = "$($package.Version)" } }
}

function Get-InstancePackage([string]$PackageName) { Get-AppxPackage -Name $PackageName }

function Register-Instance([string]$ManifestPath) {
    if ($env:TWINBERTH_HOME) { throw 'refusing to register a package under test redirection' }
    $name = ([xml](Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8)).Package.Identity.Name
    Add-AppxPackage -Register $ManifestPath -ErrorAction Stop
    @{ packageName = $name; family = (Get-AppxPackage -Name $name).PackageFamilyName }
}

# Unregistering deletes that package's app data, so only remove and a failed create may call this.
function Unregister-Instance([string]$PackageName, [string]$AppDir) {
    # No wildcards, never the main app, and only the package registered from this very folder.
    if ($PackageName -notmatch '^[A-Za-z0-9.-]+$' -or $PackageName -eq 'Claude') { throw "refusing: invalid package name '$PackageName'" }
    if ($env:TWINBERTH_HOME) { throw 'refusing to unregister a package under test redirection' }
    $package = Get-AppxPackage -Name $PackageName | Where-Object { $_.Name -eq $PackageName }
    if (-not $package) { return }
    if (([string]$package.InstallLocation).TrimEnd('\') -ne $AppDir.TrimEnd('\')) { throw "refusing: '$PackageName' is registered from another folder" }
    $package | Remove-AppxPackage -ErrorAction Stop
}

function Start-InstanceAlias([string]$Alias, [string]$DataDir) {
    # Windows PowerShell does not quote arguments itself, and the profile path may contain spaces.
    Start-Process (Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\$Alias") -ArgumentList "--user-data-dir=`"$DataDir`""
}

function Start-MainApp {
    $family = (Get-AppxPackage -Name Claude | Select-Object -Last 1).PackageFamilyName
    if (-not $family) { throw 'The main Claude Desktop app is not installed.' }
    Start-Process explorer.exe "shell:AppsFolder\$family!Claude"
}

function Get-RunningProcesses([string]$AppDir) {
    $prefix = $AppDir.TrimEnd('\') + '\'
    Get-Process | Where-Object { $_.Path -and $_.Path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) }
}
