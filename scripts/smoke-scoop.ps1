param(
    [string]$From = 'v0.3.1',
    [string]$To = 'v0.4.0',
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$stage = 'init'
trap {
    Write-Host "::error::SCOOP[$stage]: $($_.Exception.Message)"
    exit 1
}

function Invoke-Scoop {
    param([string]$Cmd, [string[]]$ScoopArgs)
    & $Cmd @ScoopArgs
    if ($LASTEXITCODE -ne 0) {
        throw "scoop $($ScoopArgs -join ' ') failed with $LASTEXITCODE"
    }
}

$stage = 'install-scoop'
$cmd = Get-Command scoop -ErrorAction SilentlyContinue
if (-not $cmd) {
    Write-Host '== install Scoop =='
    Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force
    $installer = [scriptblock]::Create((Invoke-RestMethod -UseBasicParsing 'https://get.scoop.sh'))
    & $installer -RunAsAdmin
}

$scoopRoot = $null
foreach ($candidate in @((Join-Path $env:USERPROFILE 'scoop'), (Join-Path $env:ProgramData 'scoop'))) {
    if (Test-Path (Join-Path $candidate 'shims\scoop.cmd')) {
        $scoopRoot = $candidate
        break
    }
}
if (-not $scoopRoot) {
    $cmd = Get-Command scoop -ErrorAction SilentlyContinue
    if ($cmd) {
        $scoopRoot = Split-Path (Split-Path $cmd.Source -Parent) -Parent
    }
}
if (-not $scoopRoot) { throw 'Scoop installation not found' }
$scoopCmd = Join-Path $scoopRoot 'shims\scoop.cmd'
if (-not (Test-Path $scoopCmd)) { throw "scoop.cmd not found under $scoopRoot" }
$env:SCOOP = $scoopRoot
$env:PATH = (Join-Path $scoopRoot 'shims') + ';' + $env:PATH
Write-Host "Scoop: $scoopRoot"

$stage = 'prepare-manifest'
$bucket = Join-Path $scoopRoot 'buckets\main\bucket'
if (-not (Test-Path $bucket)) {
    Invoke-Scoop -Cmd $scoopCmd -ScoopArgs @('bucket', 'add', 'main')
}
$bucketManifest = Join-Path $bucket 'hb.json'

$fromVersion = $From.TrimStart('v')
$toVersion = $To.TrimStart('v')
$fromBase = "https://github.com/MC5lan/HonestBoy-CLI/releases/download/$From"
$sumsFile = Join-Path $env:TEMP ("hb-sums-" + [guid]::NewGuid().ToString('N') + '.txt')
Invoke-WebRequest -UseBasicParsing "$fromBase/checksums.txt" -OutFile $sumsFile
$fromSums = Get-Content -LiteralPath $sumsFile
Remove-Item -LiteralPath $sumsFile -Force
$manifest = Get-Content -LiteralPath (Join-Path $RepoRoot 'scoop\hb.json') -Raw | ConvertFrom-Json
$manifest.version = $fromVersion
foreach ($arch in @('64bit', 'arm64')) {
    $platform = if ($arch -eq '64bit') { 'windows_amd64' } else { 'windows_arm64' }
    $asset = "hb_${fromVersion}_${platform}.zip"
    $line = ($fromSums | Where-Object { $_.Trim() -like "*$asset" } | Select-Object -First 1)
    if (-not $line) { throw "checksum not found for $asset" }
    $hash = ($line.Trim() -split '\s+')[0].ToLowerInvariant()
    $entry = $manifest.architecture.PSObject.Properties[$arch].Value
    $entry.url = "$fromBase/$asset"
    $entry.hash = $hash
}
$json = $manifest | ConvertTo-Json -Depth 10
[IO.File]::WriteAllText($bucketManifest, $json + "`n", (New-Object System.Text.UTF8Encoding($false)))

if (Test-Path (Join-Path $scoopRoot 'apps\hb')) {
    Invoke-Scoop -Cmd $scoopCmd -ScoopArgs @('uninstall', 'hb')
}

$stage = 'install-hb'
Write-Host "== install $From via Scoop =="
Invoke-Scoop -Cmd $scoopCmd -ScoopArgs @('install', 'hb')
$hb = Join-Path $scoopRoot 'shims\hb.exe'
if (-not (Test-Path $hb)) { throw "hb shim not found at $hb" }
$before = & $hb --version | Out-String
Write-Host $before.Trim()
if ($before -notmatch [regex]::Escape($fromVersion)) { throw "installed version is not $From" }
& $hb probe
if ($LASTEXITCODE -ne 0) { throw "hb probe failed after install: $LASTEXITCODE" }

$stage = 'upgrade-hb'
Write-Host "== upgrade $From -> $To via scoop update =="
Copy-Item -LiteralPath (Join-Path $RepoRoot 'scoop\hb.json') -Destination $bucketManifest -Force
Invoke-Scoop -Cmd $scoopCmd -ScoopArgs @('update', 'hb')
$after = & $hb --version | Out-String
Write-Host $after.Trim()
if ($after -notmatch [regex]::Escape($toVersion)) { throw "upgraded version is not $To" }
& $hb probe
if ($LASTEXITCODE -ne 0) { throw "hb probe failed after upgrade: $LASTEXITCODE" }

$stage = 'uninstall-hb'
Write-Host '== uninstall and residual check =='
Invoke-Scoop -Cmd $scoopCmd -ScoopArgs @('uninstall', 'hb')
$app = Join-Path $scoopRoot 'apps\hb'
$shim = Join-Path $scoopRoot 'shims\hb.exe'
if (Test-Path $app) { throw "residual app dir: $app" }
if (Test-Path $shim) { throw "residual shim: $shim" }
$cache = Get-ChildItem (Join-Path $scoopRoot 'cache') -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -like '*hb*' }
if ($cache) {
    Write-Host 'cache residual (expected, Scoop download cache):'
    $cache | ForEach-Object { Write-Host "  $($_.Name)" }
} else {
    Write-Host 'no hb cache residual'
}

Write-Host "SCOOP SMOKE OK: $From -> $To, uninstall clean"
