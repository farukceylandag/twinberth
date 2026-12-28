$script:SettingsFiles = 'settings.json', 'settings.local.json'
$script:DroppedSettings = 'apiKeyHelper', 'awsAuthRefresh', 'awsCredentialExport', 'forceLoginMethod', 'forceLoginOrgUUID', 'gcpAuthRefresh', 'otelHeadersHelper', 'env'

# Returns the names of the keys that were left out. Those keys keep the value the destination already had.
function Copy-SafeSettings([string]$Source, [string]$Destination) {
    $settings = Read-JsonObject $Source
    foreach ($key in $script:DroppedSettings) {
        if ($settings.PSObject.Properties[$key]) { $settings.PSObject.Properties.Remove($key); $key }
    }
    if (Test-Path -LiteralPath $Destination) {
        $own = Read-JsonObject $Destination
        foreach ($key in $script:DroppedSettings) {
            if ($own.PSObject.Properties[$key]) { $settings | Add-Member -NotePropertyName $key -NotePropertyValue $own.$key }
        }
    }
    [IO.File]::WriteAllText($Destination, ($settings | ConvertTo-Json -Depth 50), (New-Object Text.UTF8Encoding $false))
}

function Read-SafeSettings([string]$Path) {
    $settings = Read-JsonObject $Path
    foreach ($key in $script:DroppedSettings) { $settings.PSObject.Properties.Remove($key) }
    $settings
}

# "file:key" for every setting that differs between the main folder and the instance copy.
function Get-SettingsDiff($State) {
    $rules = Resolve-ShareSource $State.shareRulesWith
    if (-not $rules) { return }
    foreach ($file in $script:SettingsFiles) {
        $source = Join-Path $rules $file; $destination = Join-Path $State.configDir $file
        if (-not (Test-Path -LiteralPath $source)) { continue }
        try {
            $main = Read-SafeSettings $source
            $mine = if (Test-Path -LiteralPath $destination) { Read-SafeSettings $destination } else { New-Object psobject }
        }
        catch { "${file}:unreadable"; continue }
        $names = @($main.PSObject.Properties.Name) + @($mine.PSObject.Properties.Name) | Select-Object -Unique
        foreach ($name in $names) {
            $a = ConvertTo-Json @($main.$name) -Depth 50 -Compress; $b = ConvertTo-Json @($mine.$name) -Depth 50 -Compress
            if ($a -cne $b) { "${file}:$name" }
        }
    }
}

function Update-SettingsFromSource($State) {
    $rules = Resolve-ShareSource $State.shareRulesWith
    if (-not $rules) { return }
    foreach ($file in $script:SettingsFiles) {
        $source = Join-Path $rules $file; $destination = Join-Path $State.configDir $file
        if (-not (Test-Path -LiteralPath $source)) { continue }
        if (Test-Path -LiteralPath $destination) { Copy-Item -LiteralPath $destination "$destination.bak" -Force }
        try { $null = Copy-SafeSettings $source $destination }
        catch { $file }   # named to the caller, the other files are still applied
    }
}
