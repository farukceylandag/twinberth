function Get-UpdateDecision($MainVersion, $CopyVersion, [bool]$Running) {
    if ($MainVersion -and $CopyVersion -and -not $Running -and [version]$MainVersion -gt [version]$CopyVersion) { 'ask' } else { 'start' }
}

function Start-Instance([string]$Id) {
    $state = Get-State $Id
    if (-not $state) { throw "not_found: $Id" }
    if ($state.status -eq 'creating') { throw "unfinished: $Id" }
    $main = Get-SourceApp
    $running = [bool](Get-RunningProcesses $state.appDir)
    if ((Get-UpdateDecision $main.version $state.sourceVersion $running) -eq 'ask' -and
        (Show-Question "A newer app version is available. Update '$($state.displayName)' now?" $state.displayName)) {
        # A failed update keeps the old version, so starting is still right.
        # The launcher window is hidden, so a failure has to be shown in a box.
        try { $result = Update-Instance $Id } catch { $result = New-Result 'failed' $_.Exception.Message }
        if (-not $result.ok) { Show-Message "The update did not happen: $($result.message)" $state.displayName }
    }
    Clear-AnthropicVariables
    $blocked = @((Initialize-ConfigDirectory $state).blocked)
    if ($blocked.Count) { Write-Warning "Not shared, a different folder is in the way: $($blocked -join ', ')" }
    $env:CLAUDE_CONFIG_DIR = $state.configDir
    # The launcher window is hidden: without a box, a failed start looks like nothing happened.
    try {
        $family = Get-PackageFamily $state.packageName $state.publisher
        Start-InstanceAlias $state.alias (Get-InstanceDataDir $state.packageName $state.publisher) $family $running
    }
    catch { Show-Message "The app could not be started: $($_.Exception.Message) Try Repair in Twinberth, then restart Windows." $state.displayName }
}

# 'main' is the regular Claude Desktop: it is started as it is, with nothing prepared.
function Open-App([string]$Id) {
    if ($Id -ceq 'main') { Start-MainApp } else { $null = Start-Instance $Id }
}

function Get-LauncherPath([string]$Id) { Join-Path (Split-Path (Get-StatePath $Id)) 'launch.ps1' }

function ConvertTo-QuotedLiteral([string]$Text) { "'" + [Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($Text) + "'" }

function Write-Launcher($State) {
    $path = Get-LauncherPath $State.id
    $lib = ConvertTo-QuotedLiteral (Join-Path (Get-ProductRoot) 'engine\lib')
    $text = @(
        "`$ErrorActionPreference = 'Stop'"
        "Get-ChildItem -LiteralPath $lib -Filter *.ps1 -Recurse | ForEach-Object { . `$_.FullName }"
        "Start-Instance $(ConvertTo-QuotedLiteral $State.id)"
    ) -join "`r`n"
    [IO.Directory]::CreateDirectory((Split-Path $path)) | Out-Null
    [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding $true))
    $path
}
