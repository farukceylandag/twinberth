function Read-JsonObject([string]$Path) {
    $text = [IO.File]::ReadAllText($Path)
    try { $text | ConvertFrom-Json } catch { throw "invalid_json: $(Split-Path $Path -Leaf)" }
}

# JSON with keys that differ only by case (common in .claude.json) breaks ConvertFrom-Json.
function Read-JsonMap([string]$Path) {
    $text = [IO.File]::ReadAllText($Path)
    # Parser errors quote the file, which may hold keys, so only the file name is reported.
    try {
        if ($PSVersionTable.PSVersion.Major -ge 7) { return $text | ConvertFrom-Json -AsHashtable }
        Add-Type -AssemblyName System.Web.Extensions
        $serializer = New-Object Web.Script.Serialization.JavaScriptSerializer
        $serializer.MaxJsonLength = [int]::MaxValue
        return $serializer.DeserializeObject($text)
    }
    catch { throw "invalid_json: $(Split-Path $Path -Leaf)" }
}

function Write-JsonMap($Map, [string]$Path) {
    if ($PSVersionTable.PSVersion.Major -ge 7) { $text = $Map | ConvertTo-Json -Depth 50 }
    else {
        $serializer = New-Object Web.Script.Serialization.JavaScriptSerializer
        $serializer.MaxJsonLength = [int]::MaxValue
        $text = $serializer.Serialize($Map)
    }
    [IO.File]::WriteAllText($Path, $text, (New-Object Text.UTF8Encoding $false))
}
