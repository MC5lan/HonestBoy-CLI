param(
    [Parameter(Mandatory = $true)]
    [string]$From,
    [Parameter(Mandatory = $true)]
    [string]$To,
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
    'windows_amd64' { if ($arch -ne 'AMD64') { throw "windows_amd64 artifact on $arch host" } }
    'windows_arm64' { if ($arch -ne 'ARM64') { throw "windows_arm64 artifact on $arch host" } }
    default { throw "unsupported platform: $Platform" }
}

$asset = "hb_$($From.TrimStart('v'))_$Platform.zip"
$base = "https://github.com/MC5lan/HonestBoy-CLI/releases/download/$From"
$work = Join-Path $env:TEMP ("hb-upgrade-" + [guid]::NewGuid().ToString('N'))
$oldLocal = $env:LOCALAPPDATA
New-Item -ItemType Directory -Force -Path $work | Out-Null

try {
    $pkg = Join-Path $work 'pkg'
    Invoke-WebRequest -UseBasicParsing -Uri "$base/checksums.txt" -OutFile (Join-Path $work 'checksums.txt')
    Invoke-WebRequest -UseBasicParsing -Uri "$base/$asset" -OutFile (Join-Path $work $asset)

    $line = Select-String -Path (Join-Path $work 'checksums.txt') -Pattern ("\s" + [regex]::Escape($asset) + '$') |
        Select-Object -First 1
    if (-not $line) { throw "checksum entry not found for $asset" }
    $expected = ($line.Line -split '\s+')[0].ToLowerInvariant()
    $actual = (Get-FileHash -LiteralPath (Join-Path $work $asset) -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $expected) { throw "old SHA256 mismatch for ${asset}: $actual" }

    Expand-Archive -LiteralPath (Join-Path $work $asset) -DestinationPath $pkg -Force
    $old = Get-ChildItem -LiteralPath $pkg -Recurse -Filter 'hb.exe' | Select-Object -First 1
    if (-not $old) { throw "hb.exe not found in $asset" }

    $install = Join-Path $work 'install'
    $homeDir = Join-Path $work 'home'
    New-Item -ItemType Directory -Force -Path $install, $homeDir | Out-Null
    $dest = Join-Path $install 'hb.exe'
    Copy-Item -LiteralPath $old.FullName -Destination $dest
    $env:LOCALAPPDATA = $homeDir

    Write-Host "== before =="
    $before = & $dest --version 2>&1 | Out-String
    Write-Host $before.Trim()
    if ($LASTEXITCODE -ne 0) { throw "old --version failed: $LASTEXITCODE" }
    if ($before -notmatch [regex]::Escape($From.TrimStart('v'))) {
        throw "old binary is not $From"
    }

    Write-Host "== upgrade $From -> $To =="
    $upgradeLog = Join-Path $work 'upgrade.log'
    $prevEA = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    & $dest upgrade --dest $dest --timeout 10m *> $upgradeLog
    $upgradeCode = $LASTEXITCODE
    $ErrorActionPreference = $prevEA
    Get-Content -LiteralPath $upgradeLog | Write-Host
    if ($upgradeCode -ne 0) { throw "upgrade failed: $upgradeCode" }

    Write-Host "== after =="
    $after = & $dest --version 2>&1 | Out-String
    Write-Host $after.Trim()
    if ($LASTEXITCODE -ne 0) { throw "new --version failed: $LASTEXITCODE" }
    if ($after -notmatch [regex]::Escape($To.TrimStart('v'))) {
        throw "upgrade did not produce $To"
    }

    Write-Host "== residual =="
    $files = @(Get-ChildItem -LiteralPath $install -Force -File)
    $files | ForEach-Object { Write-Host $_.Name }
    if ($files | Where-Object { $_.Name -like '*.old' }) {
        throw "residual .old left after upgrade"
    }
    Get-ChildItem -LiteralPath $homeDir -Recurse -File -ErrorAction SilentlyContinue |
        ForEach-Object { Write-Host "home: $($_.FullName.Substring($homeDir.Length + 1))" }

    # Uninstall means removing these temp dirs; finally does that.
    Write-Host "UPGRADE SMOKE OK: $From -> $To"
}
finally {
    $env:LOCALAPPDATA = $oldLocal
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
