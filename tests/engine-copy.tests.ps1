Test-That 'installing from a folder with brackets still copies the engine' {
    $engine = Join-Path $env:TWINBERTH_HOME 'repo [1]\engine'
    [IO.Directory]::CreateDirectory("$engine\lib\core") | Out-Null
    [IO.File]::WriteAllText("$engine\lib\core\X.ps1", '# x')
    [IO.File]::WriteAllText("$engine\twinberth.ps1", '# entry')
    $saved = $script:LibDir
    try { $script:LibDir = "$engine\lib"; Copy-Engine }
    finally { $script:LibDir = $saved }
    Assert-Equal $true (Test-Path -LiteralPath (Join-Path (Get-ProductRoot) 'engine\lib\core\X.ps1'))
}
Test-That 'a copy that yields nothing keeps the installed engine' {
    $engine = Join-Path $env:TWINBERTH_HOME 'broken\engine'
    [IO.Directory]::CreateDirectory("$engine\lib") | Out-Null
    $installed = Join-Path (Get-ProductRoot) 'engine\lib'
    [IO.Directory]::CreateDirectory($installed) | Out-Null
    [IO.File]::WriteAllText("$installed\Old.ps1", '# old')
    $saved = $script:LibDir
    try { $script:LibDir = "$engine\lib"; try { Copy-Engine } catch { } }
    finally { $script:LibDir = $saved }
    Assert-Equal $true (Test-Path -LiteralPath "$installed\Old.ps1")
}
Test-That 'the engine copy holds no files from an earlier version' {
    $lib = Join-Path (Get-ProductRoot) 'engine\lib'
    [IO.Directory]::CreateDirectory($lib) | Out-Null
    [IO.File]::WriteAllText("$lib\Gone.ps1", 'function Test-Stale {}')
    Copy-Engine
    Assert-Equal $false (Test-Path "$lib\Gone.ps1")
    Assert-Equal $true (@(Get-ChildItem $lib -Filter *.ps1 -Recurse).Count -gt 0)
}
