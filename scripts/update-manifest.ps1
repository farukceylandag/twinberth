# Writes latest.json, which installed apps read to learn about a newer version.
param([Parameter(Mandatory)][string]$Installer, [Parameter(Mandatory)][string]$Tag, [Parameter(Mandatory)][string]$Notes, [Parameter(Mandatory)][string]$Out)
$ErrorActionPreference = 'Stop'
$name = Split-Path $Installer -Leaf
$manifest = [ordered]@{
    version = $Tag.TrimStart('v')
    notes = [string][IO.File]::ReadAllText($Notes).Trim()
    pub_date = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
    platforms = @{ 'windows-x86_64' = @{
            signature = [IO.File]::ReadAllText("$Installer.sig").Trim()
            url = "https://github.com/farukceylandag/twinberth/releases/download/$Tag/$name"
        }
    }
}
[IO.File]::WriteAllText($Out, ($manifest | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding $false))
