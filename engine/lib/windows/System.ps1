function Test-SupportedOs { [Environment]::OSVersion.Version.Build -ge 22000 -and $env:PROCESSOR_ARCHITECTURE -eq 'AMD64' }

function Test-DeveloperMode {
    $key = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' -ErrorAction SilentlyContinue
    $key.AllowDevelopmentWithoutDevLicense -eq 1
}

function Get-FreeDiskGb([string]$Path) { [math]::Round((New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Path))).AvailableFreeSpace / 1GB, 1) }

# Explorer keeps icons cached until it is told they changed.
function Update-ShellIcons {
    # Only a courtesy to Explorer: a PC that refuses to compile this still gets its app.
    try {
        Add-Type -Namespace Twinberth -Name Shell -MemberDefinition '[System.Runtime.InteropServices.DllImport("shell32.dll")] public static extern void SHChangeNotify(int e, uint f, System.IntPtr a, System.IntPtr b);'
        [Twinberth.Shell]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)
    }
    catch { }
}

function Show-Message([string]$Text, [string]$Title) {
    Add-Type -AssemblyName System.Windows.Forms
    $null = [Windows.Forms.MessageBox]::Show($Text, $Title, 'OK', 'Warning')
}

function Show-Question([string]$Text, [string]$Title) {
    Add-Type -AssemblyName System.Windows.Forms
    [Windows.Forms.MessageBox]::Show($Text, $Title, 'YesNo', 'Question') -eq 'Yes'
}
