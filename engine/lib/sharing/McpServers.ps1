function Get-McpServers {
    $path = Join-Path (Get-UserHome) '.claude.json'
    if (-not (Test-Path -LiteralPath $path)) { return @{} }
    $map = Read-JsonMap $path
    if ($map['mcpServers']) { $map['mcpServers'] } else { @{} }
}

function Get-McpServerNames { foreach ($name in @((Get-McpServers).Keys)) { $name } }

function Copy-McpServers([string[]]$Names, [string]$ConfigDir) {
    $all = Get-McpServers
    $path = Join-Path $ConfigDir '.claude.json'
    $target = if (Test-Path -LiteralPath $path) { Read-JsonMap $path } else { @{} }
    if (-not $target['mcpServers']) { $target['mcpServers'] = @{} }
    foreach ($name in $Names) { if (@($all.Keys) -ccontains $name) { $target['mcpServers'][$name] = $all[$name] } }
    Write-JsonMap $target $path
}
