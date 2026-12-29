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

function Start-AliasProcess([string]$Alias, [string]$DataDir) {
    # Windows PowerShell does not quote arguments itself, and the profile path may contain spaces.
    Start-Process (Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\$Alias") -ArgumentList "--user-data-dir=`"$DataDir`""
}

# Activation through the Windows shell does not pass CLAUDE_CONFIG_DIR on, so this start is only there to
# make Windows accept the alias. It gets an empty data folder: the process is ours, seconds old and never
# touches the signed-in profile, so ending it loses nothing.
function Start-PackageOnce([string]$Family, [string]$DataDir) {
    if (-not ('Twinberth.Activation' -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
namespace Twinberth {
    [ComImport, Guid("2e941141-7f97-4756-ba1d-9decde894a3d"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IActivationManager {
        void ActivateApplication([MarshalAs(UnmanagedType.LPWStr)] string appId, [MarshalAs(UnmanagedType.LPWStr)] string arguments, int options, out uint processId);
    }
    [ComImport, Guid("45BA127D-10A8-46EA-8AB7-56EA9078943C")]
    public class ActivationManager { }
    public static class Activation {
        public static int Start(string appId, string arguments) {
            uint processId;
            ((IActivationManager)new ActivationManager()).ActivateApplication(appId, arguments, 0, out processId);
            return (int)processId;
        }
    }
}
"@
    }
    $id = [Twinberth.Activation]::Start("$Family!Claude", "--user-data-dir=`"$DataDir`"")
    Start-Sleep -Seconds 3
    Stop-Process -Id $id -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
}

# After a package is registered again, Windows can refuse its alias ("no package identity") until the
# package has been activated once.
function Start-InstanceAlias([string]$Alias, [string]$DataDir, [string]$Family, [bool]$Running) {
    try { Start-AliasProcess $Alias $DataDir }
    catch {
        if ($Running) { throw }
        $empty = Join-Path ([IO.Path]::GetTempPath()) "twinberth-activate-$([guid]::NewGuid().ToString('N'))"
        try { Start-PackageOnce $Family $empty }
        finally { Remove-Item -LiteralPath $empty -Recurse -Force -ErrorAction SilentlyContinue }
        Start-AliasProcess $Alias $DataDir
    }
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
