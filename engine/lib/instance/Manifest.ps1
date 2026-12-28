$script:KnownCapabilities = 'runFullTrust', 'localSystemServices', 'packagedServices', 'unvirtualizedResources', 'internetClient'
$script:DroppedCapabilities = 'localSystemServices', 'packagedServices'
$script:KnownExtensions = 'windows.startupTask', 'windows.protocol', 'windows.appExecutionAlias', 'windows.appExtension', 'windows.service', 'windows.firewallRules'
$script:KeptExtensions = @('windows.protocol')
$script:KnownApplications = 'Claude', 'SshAskpass', 'SshProxy', 'MakeDataFolder', 'ClaudeDirect'
$script:MainApplication = 'Claude'
$script:Uap5 = 'http://schemas.microsoft.com/appx/manifest/uap/windows10/5'

function Get-UnknownManifestItems([xml]$Xml) {
    $Xml.SelectNodes("//*[local-name()='Capability']") | Where-Object { $script:KnownCapabilities -cnotcontains $_.Name } | ForEach-Object { "capability:$($_.Name)" }
    $Xml.SelectNodes("//*[local-name()='Extension']") | Where-Object { $script:KnownExtensions -cnotcontains $_.Category } | ForEach-Object { "extension:$($_.Category)" }
    $Xml.SelectNodes("//*[local-name()='Application']") | Where-Object { $script:KnownApplications -cnotcontains $_.Id } | ForEach-Object { "application:$($_.Id)" }
}

function Remove-ManifestNodes([xml]$Xml, [scriptblock]$Filter, [string]$XPath) {
    foreach ($node in @($Xml.SelectNodes($XPath) | Where-Object $Filter)) { [void]$node.ParentNode.RemoveChild($node) }
}

function ConvertTo-InstanceManifest([xml]$Xml, [string]$PackageName, [string]$Publisher, [string]$DisplayName, [string]$Alias) {
    $m = $Xml.Clone()
    $m.Package.Identity.Name = $PackageName
    $m.Package.Identity.Publisher = $Publisher
    $m.Package.Properties.DisplayName = $DisplayName
    $m.Package.Properties.PublisherDisplayName = $DisplayName

    Remove-ManifestNodes $m { $_.Id -cne $script:MainApplication } "//*[local-name()='Application']"
    Remove-ManifestNodes $m { $script:KeptExtensions -cnotcontains $_.Category } "//*[local-name()='Extension']"
    Remove-ManifestNodes $m { $script:DroppedCapabilities -ccontains $_.Name } "//*[local-name()='Capability']"
    Remove-ManifestNodes $m { $true } "//*[local-name()='RegistryWriteVirtualization']"

    foreach ($visual in $m.SelectNodes("//*[local-name()='VisualElements']")) {
        $visual.SetAttribute('DisplayName', $DisplayName)
        $visual.SetAttribute('AppListEntry', 'none')   # our own shortcut runs the launcher instead
    }

    $application = $m.SelectSingleNode("//*[local-name()='Application']")
    $extensions = $application.SelectSingleNode("*[local-name()='Extensions']")
    if (-not $extensions) { $extensions = $application.AppendChild($m.CreateElement('Extensions', $m.DocumentElement.NamespaceURI)) }
    $extension = $m.CreateElement('uap5', 'Extension', $script:Uap5)
    $extension.SetAttribute('Category', 'windows.appExecutionAlias')
    $extension.SetAttribute('Executable', $application.Executable)
    $extension.SetAttribute('EntryPoint', 'Windows.FullTrustApplication')
    $holder = $m.CreateElement('uap5', 'AppExecutionAlias', $script:Uap5)
    $entry = $m.CreateElement('uap5', 'ExecutionAlias', $script:Uap5)
    $entry.SetAttribute('Alias', $Alias)
    [void]$holder.AppendChild($entry); [void]$extension.AppendChild($holder); [void]$extensions.AppendChild($extension)

    Remove-ManifestNodes $m { -not $_.SelectSingleNode('*') } "//*[local-name()='Extensions']"
    $m
}
