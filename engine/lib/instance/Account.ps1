# 'main' stands for the regular Claude Desktop, whose Claude Code folder is the default one.
function Get-AccountPlaces {
    @{ id = 'main'; name = 'Claude Desktop'; configDir = '' }
    foreach ($state in @(Get-AllStates)) { @{ id = $state.id; name = $state.displayName; configDir = [string]$state.configDir } }
}

# The account of one app, and the names of the other apps signed in to the same one.
function Get-AccountReport([string]$Id) {
    $places = @(Get-AccountPlaces)
    $own = $places | Where-Object { $_.id -ceq $Id }
    $account = Get-CodeAccount $own.configDir
    $alsoIn = @()
    if ($account.loggedIn -and $account.email) {
        foreach ($place in $places | Where-Object { $_.id -cne $Id -and $_.configDir -ne $own.configDir }) {
            if ((Get-CodeAccount $place.configDir).email -eq $account.email) { $alsoIn += $place.name }
        }
    }
    @{ loggedIn = $account.loggedIn; email = $account.email; unknown = [bool]$account.unknown; alsoIn = $alsoIn }
}

# Signs Claude Code in and opens the app, where its own sign-in is done with the same account.
function Connect-Account([string]$Id) {
    if (-not (Test-CodeInstalled)) { return New-Result 'no_cli' 'Claude Code is not installed.' }
    if ($Id -ceq 'main') { Start-CodeLogin ''; return New-Result 'ok' }
    $state = Get-State $Id
    $null = Initialize-ConfigDirectory $state
    Start-CodeLogin $state.configDir
    $null = Start-Instance $Id
    New-Result 'ok'
}
