param(
    [Parameter(Mandatory = $true)]
    [string]$Version,
    [Parameter(Mandatory = $true)]
    [string]$Platform
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

# On ARM64, an x64 PowerShell reports the native arch in ARCHITEW6432.
$arch = $env:PROCESSOR_ARCHITECTURE
if ($env:PROCESSOR_ARCHITEW6432) { $arch = $env:PROCESSOR_ARCHITEW6432 }
switch ($Platform) {
    'windows_amd64' {
        if ($arch -ne 'AMD64') { throw "windows_amd64 artifact on $arch host" }
    }
    'windows_arm64' {
        if ($arch -ne 'ARM64') { throw "windows_arm64 artifact on $arch host" }
    }
    default { throw "unsupported platform: $Platform" }
}

$asset = "hb_$($Version.TrimStart('v'))_$Platform.zip"
$base = "https://github.com/MC5lan/HonestBoy-CLI/releases/download/$Version"
$work = Join-Path $env:TEMP ("hb-release-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $work | Out-Null

try {
    Write-Host "== release $Version / $asset ($arch) =="
    Invoke-WebRequest -UseBasicParsing -Uri "$base/checksums.txt" -OutFile (Join-Path $work 'checksums.txt')
    Invoke-WebRequest -UseBasicParsing -Uri "$base/$asset" -OutFile (Join-Path $work $asset)

    $line = Select-String -Path (Join-Path $work 'checksums.txt') -Pattern ("\s" + [regex]::Escape($asset) + '$') |
        Select-Object -First 1
    if (-not $line) { throw "checksum entry not found for $asset" }
    $expected = ($line.Line -split '\s+')[0].ToLowerInvariant()
    $actual = (Get-FileHash -LiteralPath (Join-Path $work $asset) -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $expected) {
        throw "SHA256 mismatch for ${asset}: expected $expected got $actual"
    }
    Write-Host "SHA256 OK: $actual"

    $unpacked = Join-Path $work 'unpacked'
    Expand-Archive -LiteralPath (Join-Path $work $asset) -DestinationPath $unpacked -Force
    $bin = Get-ChildItem -LiteralPath $unpacked -Recurse -Filter 'hb.exe' | Select-Object -First 1
    if (-not $bin) { throw "hb.exe not found in $asset" }

    $smoke = Join-Path $PSScriptRoot 'smoke-windows.ps1'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $smoke -Hb $bin.FullName
    if ($LASTEXITCODE -ne 0) { throw "binary smoke failed: $LASTEXITCODE" }
}
finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
