Test-That 'an account used by two apps is reported with their names' {
    . $script:Fakes
    $null = New-Work
    function Get-CodeAccount([string]$ConfigDir) { @{ loggedIn = $true; email = 'A@example.com' } }
    $report = Get-AccountReport 'Work'
    Assert-Equal 'A@example.com' $report.email
    Assert-Equal 'Claude Desktop' ($report.alsoIn -join ',')
    Assert-Equal 'Work' ((Get-AccountReport 'main').alsoIn -join ',')
    Clear-Env
}
Test-That 'different accounts raise no warning, and no account means none' {
    . $script:Fakes
    $null = New-Work
    $work = (Get-State 'Work').configDir
    function Get-CodeAccount([string]$ConfigDir) {
        if ($ConfigDir -eq $work) { @{ loggedIn = $true; email = 'work@example.com' } } else { @{ loggedIn = $false; email = '' } }
    }
    Assert-Equal 0 @((Get-AccountReport 'Work').alsoIn).Count
    Assert-Equal 0 @((Get-AccountReport 'main').alsoIn).Count
    Clear-Env
}
Test-That 'connecting signs in with the folder of that app and opens it' {
    . $script:Fakes
    $null = New-Work
    $script:login = $null; $script:opened = @()
    function Test-CodeInstalled { $true }
    function Start-CodeLogin([string]$ConfigDir) { $script:login = $ConfigDir }
    function Start-InstanceAlias($Alias, $DataDir) { $script:opened += $Alias }
    $null = Connect-Account 'Work'
    Assert-Equal (Get-State 'Work').configDir $script:login
    Assert-Equal 1 $script:opened.Count
    $null = Connect-Account 'main'
    Assert-Equal '' $script:login
    Assert-Equal 1 $script:opened.Count
    Clear-Env
}

Test-That 'no app may take the id of the main app' {
    . $script:Fakes
    Assert-Equal 'name_taken' (New-Instance @{ name = 'main' }).code
    Clear-Env
}
