Test-That 'the update manifest names the version, the signed installer and its address' {
    $dir = $env:TWINBERTH_HOME
    [IO.File]::WriteAllText("$dir\Twinberth_9.8.7_x64-setup.exe", 'installer')
    [IO.File]::WriteAllText("$dir\Twinberth_9.8.7_x64-setup.exe.sig", "c2ln`n")
    [IO.File]::WriteAllText("$dir\notes.md", '- A "quoted" note')
    & (Join-Path $PSScriptRoot '..\scripts\update-manifest.ps1') -Installer "$dir\Twinberth_9.8.7_x64-setup.exe" -Tag 'v9.8.7' -Notes "$dir\notes.md" -Out "$dir\latest.json"
    $manifest = [IO.File]::ReadAllText("$dir\latest.json") | ConvertFrom-Json
    Assert-Equal '9.8.7' $manifest.version
    Assert-Equal '- A "quoted" note' $manifest.notes
    Assert-Equal 'c2ln' $manifest.platforms.'windows-x86_64'.signature
    Assert-Equal 'https://github.com/farukceylandag/twinberth/releases/download/v9.8.7/Twinberth_9.8.7_x64-setup.exe' $manifest.platforms.'windows-x86_64'.url
}
