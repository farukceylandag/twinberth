# A freshly copied folder is often held open for a moment (virus scanner, indexer), so moves are retried.
function Move-Folder([string]$From, [string]$To) {
    for ($attempt = 1; ; $attempt++) {
        try { [IO.Directory]::Move($From, $To); return }
        catch { if ($attempt -ge 20) { throw }; Start-Sleep -Milliseconds 500 }
    }
}

function Test-SamePath([string]$A, [string]$B) {
    if (-not $A -or -not $B -or -not [IO.Path]::IsPathRooted($A)) { return $false }
    [IO.Path]::GetFullPath($A).TrimEnd('\') -eq [IO.Path]::GetFullPath($B).TrimEnd('\')
}

function Test-IsLink($Path) {
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    [bool]($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint))
}

function Get-LinkTargetPath([string]$Path) { ([string]@((Get-Item -LiteralPath $Path -Force).Target)[0]).TrimEnd('\') }

function Remove-Link([string]$Path) {
    if (-not (Test-IsLink $Path)) { return $false }
    [IO.Directory]::Delete($Path)   # non-recursive: removes the link, never the target
    $true
}

function New-SharedLink([string]$Source, [string]$Destination) {
    if (Test-IsLink $Destination) {
        $target = [string]@((Get-Item -LiteralPath $Destination -Force).Target)[0]
        if ($target.TrimEnd('\') -eq $Source.TrimEnd('\')) { return 'already' }
        return 'blocked'
    }
    if (Test-Path -LiteralPath $Destination) {
        if (-not (Test-Path -LiteralPath $Destination -PathType Container)) { return 'blocked' }
        if (Get-ChildItem -LiteralPath $Destination -Force | Select-Object -First 1) { return 'blocked' }
        [IO.Directory]::Delete($Destination)
    }
    [IO.Directory]::CreateDirectory($Source) | Out-Null
    # Windows PowerShell reads [ ] in -Target as wildcards, PowerShell 7 takes it literally (measured).
    $target = if ($PSVersionTable.PSVersion.Major -lt 6) { [Management.Automation.WildcardPattern]::Escape($Source) } else { $Source }
    New-Item -ItemType Junction -Path $Destination -Target $target -ErrorAction Stop | Out-Null
    'linked'
}

# The size of a folder's files, rounded up to whole megabytes.
function Get-FolderMb([string]$Path) {
    $bytes = (Get-ChildItem -LiteralPath $Path -Recurse -File -Force | Measure-Object Length -Sum).Sum
    [int][Math]::Ceiling($bytes / 1MB)
}

# Deletes a folder without ever walking through a junction.
function Remove-TreeSafe([string]$Path) {
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return }
    if (Remove-Link $Path) { return }
    foreach ($child in [IO.Directory]::GetDirectories($Path)) { Remove-TreeSafe $child }
    foreach ($file in [IO.Directory]::GetFiles($Path)) { [IO.File]::SetAttributes($file, 'Normal'); [IO.File]::Delete($file) }
    [IO.Directory]::Delete($Path)
}
