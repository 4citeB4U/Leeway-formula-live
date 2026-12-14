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

$listener = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
if (-not $listener) {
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
        $listener = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
    } while (-not $listener -and (Get-Date) -lt $deadline)
    if (-not $listener) {
        if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force }
        throw "Formula listener did not bind port $Port"
    }
}

Invoke-RestMethod -Uri "http://$HostAddress`:$Port/runtime/formula/v1/health" -TimeoutSec 3

