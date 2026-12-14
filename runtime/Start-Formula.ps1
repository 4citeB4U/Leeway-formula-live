# LEEWAY FORMULA V1 — PORTABLE NATIVE NODE.JS LAUNCHER (NO DOCKER)
[CmdletBinding()]
param(
    [ValidateRange(1024, 65535)]
    [int]$Port = 4001,
    [ValidateSet('127.0.0.1', '0.0.0.0')]
    [string]$HostAddress = '127.0.0.1',
    [switch]$NoWait
)

$ErrorActionPreference = 'Stop'
$formulaDir = (Resolve-Path (Join-Path $PSScriptRoot '.')).Path
$serverPath = Join-Path $formulaDir 'server.mjs'
$node = Get-Command node -ErrorAction Stop

$healthUri = "http://$HostAddress`:$Port/runtime/formula/v1/health"
$health = $null
try { $health = Invoke-RestMethod -Uri $healthUri -TimeoutSec 2 } catch { }
if (-not $health) {
    $environment = @{ PORT = [string]$Port; HOST = $HostAddress }
    $process = Start-Process -FilePath $node.Source `
        -ArgumentList @($serverPath) `
        -WorkingDirectory $formulaDir `
        -Environment $environment `
        -PassThru
    if ($NoWait) { return }
    $deadline = (Get-Date).AddSeconds(10)
    do {
        Start-Sleep -Milliseconds 250
        try { $health = Invoke-RestMethod -Uri $healthUri -TimeoutSec 2 } catch { $health = $null }
    } while (-not $health -and (Get-Date) -lt $deadline)
    if (-not $health) {
        if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force }
        throw "Formula health endpoint did not become ready at $healthUri"
    }
}

if ($health.service -ne 'leeway-formula' -or $health.scope -ne 'formula-only' -or
    $health.kernelIntegrity -ne 'VERIFIED_AT_STARTUP') {
    throw 'Formula health response did not identify the canonical Formula-only service'
}
$health

