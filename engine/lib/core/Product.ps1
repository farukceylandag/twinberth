$script:ProductName = 'twinberth'   # codename; becomes permanent before the first release

function Get-UserHome { if ($env:TWINBERTH_HOME) { $env:TWINBERTH_HOME } else { $env:USERPROFILE } }

function Get-ProductRoot { Join-Path (Get-UserHome) ".$script:ProductName" }

function ConvertTo-InstanceId([string]$DisplayName) {
    # Turkish letters first: dotless i has no Unicode decomposition.
    $text = $DisplayName.Replace([string][char]0x131, 'i').Replace([string][char]0x130, 'I')
    $text = $text.Normalize([Text.NormalizationForm]::FormD) -creplace '\p{Mn}', ''
    $words = [regex]::Split($text, '[^A-Za-z0-9]+') | Where-Object { $_ }
    $id = -join ($words | ForEach-Object { $_.Substring(0, 1).ToUpperInvariant() + $_.Substring(1) })
    if ($id -match '^[0-9]') { $id = "App$id" }
    if ($id.Length -lt 3) {
        $sha = [Security.Cryptography.SHA256]::Create()
        $hash = -join ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($DisplayName))[0..2] | ForEach-Object { $_.ToString('x2') })
        $id = if ($id) { "$id$hash" } else { "App$hash" }
    }
    if ($id.Length -gt 40) { $id = $id.Substring(0, 40) }
    $id
}

function ConvertTo-CommandName([string]$DisplayName) { (ConvertTo-InstanceId $DisplayName).ToLowerInvariant() }
