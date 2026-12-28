. (Join-Path $PSScriptRoot 'support\Fakes.ps1')

function Add-Logo($Dir, $Text) {
    [IO.Directory]::CreateDirectory("$Dir\assets") | Out-Null
    [IO.File]::WriteAllText("$Dir\assets\Square44x44Logo.targetsize-96.png", $Text)
}

Test-That 'check and list return the icon the installed app and each copy already have' {
    . $script:Fakes
    Add-Logo $script:source 'main'
    $null = New-Work
    Add-Logo (Get-State 'Work').appDir 'copy'
    Assert-Equal "data:image/png;base64,$([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('main')))" (Get-CheckResult).icon
    Assert-Equal "data:image/png;base64,$([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('copy')))" @(Get-InstanceList)[0].icon
    Clear-Env
}

Test-That 'a missing icon is an empty string' {
    . $script:Fakes
    Assert-Equal '' (Get-CheckResult).icon
    Clear-Env
}

Test-That 'check returns the Code and Chat glyphs of the installed app' {
    . $script:Fakes
    [IO.Directory]::CreateDirectory("$script:source\app\resources") | Out-Null
    [IO.File]::WriteAllText("$script:source\app\resources\JumpList-Code-Dark.ico", 'code')
    [IO.File]::WriteAllText("$script:source\app\resources\JumpList-Chat-Dark.ico", 'chat')
    $check = Get-CheckResult
    Assert-Equal "data:image/x-icon;base64,$([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('code')))" $check.codeIcon
    Assert-Equal "data:image/x-icon;base64,$([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('chat')))" $check.chatIcon
    Clear-Env
}
