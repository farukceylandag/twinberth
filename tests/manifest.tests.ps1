function Get-Fixture { $x = New-Object Xml.XmlDocument; $x.Load((Join-Path $PSScriptRoot 'support\fixtures\manifest.xml')); $x }
function Get-Result { ConvertTo-InstanceManifest (Get-Fixture) 'Twinberth.Work' 'CN=Twinberth-Work' 'Work App' 'work.exe' }
function Find-Nodes($Xml, $Path) { @($Xml.SelectNodes($Path)) }
function Get-Categories($Xml) { (Find-Nodes $Xml "//*[local-name()='Extension']" | ForEach-Object { $_.Category } | Sort-Object) -join ',' }

Test-That 'identity and publisher are replaced, version kept' {
    $i = (Get-Result).Package.Identity
    Assert-Equal 'Twinberth.Work|CN=Twinberth-Work|1.2.3.4' "$($i.Name)|$($i.Publisher)|$($i.Version)"
}
Test-That 'no vendor name is left in any display name' {
    $m = Get-Result
    Assert-Equal 'Work App' $m.Package.Properties.DisplayName
    Assert-Equal 'Work App' $m.Package.Properties.PublisherDisplayName
    Assert-Equal 0 (Find-Nodes $m "//*[local-name()='VisualElements'][@DisplayName!='Work App']").Count
}
Test-That 'only the main application stays and it is hidden from Start' {
    $m = Get-Result
    Assert-Equal 'Claude' ((Find-Nodes $m "//*[local-name()='Application']" | ForEach-Object Id) -join ',')
    Assert-Equal 'none' $m.SelectSingleNode("//*[local-name()='VisualElements']").AppListEntry
}
Test-That 'only protocol and our alias remain as extensions' {
    $m = Get-Result
    Assert-Equal 'windows.appExecutionAlias,windows.protocol' (Get-Categories $m)
    Assert-Equal 'work.exe' ((Find-Nodes $m "//*[local-name()='ExecutionAlias']" | ForEach-Object Alias) -join ',')
    Assert-Equal 0 (Find-Nodes $m "//*[local-name()='Package']/*[local-name()='Extensions']").Count
}
Test-That 'service capabilities and registry virtualization settings are removed' {
    $m = Get-Result
    Assert-Equal 'runFullTrust,unvirtualizedResources,internetClient' ((Find-Nodes $m "//*[local-name()='Capability']" | ForEach-Object Name) -join ',')
    Assert-Equal 0 (Find-Nodes $m "//*[local-name()='RegistryWriteVirtualization']").Count
}
Test-That 'source document is not modified' {
    $x = Get-Fixture; $before = $x.OuterXml
    $null = ConvertTo-InstanceManifest $x 'A.B' 'CN=A' 'n' 'n.exe'
    Assert-Equal $before $x.OuterXml
}
Test-That 'display name is xml safe' {
    $m = ConvertTo-InstanceManifest (Get-Fixture) 'Twinberth.AB' 'CN=Twinberth-AB' 'A & <B>' 'ab.exe'
    Assert-Equal 'A & <B>' ([xml]$m.OuterXml).Package.Properties.DisplayName
}
Test-That 'known manifest has no unknown items' { Assert-Equal 0 @(Get-UnknownManifestItems (Get-Fixture)).Count }
Test-That 'unknown capability, extension and application are reported' {
    $x = Get-Fixture
    $x.SelectSingleNode("//*[local-name()='Capability']").SetAttribute('Name', 'newThing')
    $x.SelectSingleNode("//*[local-name()='Extension']").SetAttribute('Category', 'windows.newKind')
    $x.SelectSingleNode("//*[local-name()='Application'][@Id='SshProxy']").SetAttribute('Id', 'NewApp')
    Assert-Equal 'application:NewApp,capability:newThing,extension:windows.newKind' ((Get-UnknownManifestItems $x | Sort-Object) -join ',')
}

Test-That 'the package family is derived the way Windows does it' {
    Assert-Equal 'Claude2_jm1nafrwnhv80' (Get-PackageFamily 'Claude2' 'CN=Claude2Local')
}
Test-That 'a sign-in link reaches the instance in its own data folder' {
    $protocol = (Get-Result).SelectSingleNode("//*[local-name()='Protocol']")
    $family = Get-PackageFamily 'Twinberth.Work' 'CN=Twinberth-Work'
    Assert-Equal "--user-data-dir=`"$env:LOCALAPPDATA\Packages\$family\LocalCache\Roaming\Claude`" -- `"%1`"" $protocol.Parameters
}
