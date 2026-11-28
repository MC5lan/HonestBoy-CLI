param(
    [Parameter(Mandatory = $true)]
    [string]$Hb
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Hb)) {
    Write-Host "hb binary not found: $Hb" -ForegroundColor Red
    exit 2
}

Write-Host "== version =="
& $Hb --version
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "== probe (offline Gate) =="
& $Hb probe
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "== doctor (non-TTY) =="
& $Hb doctor
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "== no args, non-TTY: must print help, not start init/TUI =="
$helpFile = Join-Path $env:TEMP 'hb-noargs.txt'
& $Hb *> $helpFile
$helpCode = $LASTEXITCODE
if ($helpCode -ne 0) {
    Write-Host "no-args exit code: $helpCode" -ForegroundColor Red
    Get-Content -LiteralPath $helpFile
    exit $helpCode
}
$help = Get-Content -LiteralPath $helpFile -Raw
if ($help -notmatch 'hb - Honest Boy CLI') {
    Write-Host 'no-args output did not contain help header:' -ForegroundColor Red
    Write-Host $help
    exit 1
}
Write-Host "no-args help OK ($(($help -split "`n").Count) lines)"

Write-Host 'SMOKE OK'
