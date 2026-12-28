# Entry point of the Twinberth engine. Prints exactly one JSON object { ok, code, message, data }.
param(
    [string]$Action, [string]$Id, [string]$Name, [string]$Command, [string]$ShareHistoryWith, [string]$ShareRulesWith,
    [string]$Color, [string[]]$Mcp, [switch]$DeleteConfig, [string]$AppDir, [string]$ConfigDir, [string]$IconDataFile
)
$ErrorActionPreference = 'Stop'
$WarningPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false

function Invoke-Action {
    if ($Action -in 'open', 'update', 'repair', 'icon', 'remove', 'settings-diff', 'settings-apply') {
        if ($Id -cnotmatch '^[A-Za-z][A-Za-z0-9]{0,39}$') { return New-Result 'bad_arguments' 'A valid -Id is required.' }
        if (-not (Get-State $Id)) { return New-Result 'not_found' "No instance called '$Id'." }
    }
    $data = { param($value) New-Result 'ok' '' $value }
    switch ($Action) {
        'check' { & $data (Get-CheckResult) }
        'list' { & $data @(Get-InstanceList) }
        'mcp-list' { & $data @(Get-McpServerNames) }
        'create' { New-Instance @{ name = $Name; command = $Command; shareHistoryWith = $ShareHistoryWith; shareRulesWith = $ShareRulesWith; color = $Color; iconData = $IconDataFile; mcp = @($Mcp | ForEach-Object { $_ -split ',' } | Where-Object { $_ }) } }
        'open' { $null = Start-Instance $Id; New-Result 'ok' }
        'update' { Update-Instance $Id }
        'repair' { Repair-Instance $Id }
        'icon' { Set-InstanceIcon $Id $IconDataFile }
        'remove' { Remove-Instance $Id -DeleteConfig:$DeleteConfig }
        'adopt' { Import-Instance $AppDir $ConfigDir }
        'settings-diff' { & $data @(Get-SettingsDiff (Get-State $Id)) }
        'settings-apply' { $skipped = @(Update-SettingsFromSource (Get-State $Id)); New-Result 'ok' '' $skipped }
        default { New-Result 'bad_action' "Unknown action '$Action'." }
    }
}

try {
    Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'lib') -Filter *.ps1 -Recurse | ForEach-Object { . $_.FullName }
    $result = if ($args.Count) { New-Result 'bad_arguments' 'Unknown argument.' } else { @(Invoke-Action)[-1] }
}
catch { $result = @{ ok = $false; code = 'failed'; message = $_.Exception.Message; detail = $null } }
[ordered]@{ ok = $result.ok; code = $result.code; message = $result.message; data = $result.detail } | ConvertTo-Json -Depth 10 -Compress
exit ([int](-not $result.ok))
