#requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$filesToParse = @(
    (Join-Path $root 'LegacyWin.ps1'),
    (Join-Path $root 'src\LegacyWin.Core.psm1'),
    $PSCommandPath
)

foreach ($file in $filesToParse) {
    $tokens = $null
    $parseErrors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tokens, [ref]$parseErrors) | Out-Null
    if ($parseErrors.Count -gt 0) {
        $details = $parseErrors | ForEach-Object { "$($_.Message) (línea $($_.Extent.StartLineNumber))" }
        throw "Error de sintaxis en ${file}: $($details -join '; ')"
    }
}

Import-Module (Join-Path $root 'src\LegacyWin.Core.psm1') -Force

$lowMemory = Get-LwRecommendations -CpuLoadPct 5 -MemoryUsedPct 91 -AvailableMemoryMB 900 -StartupCount 2 -Disks @()
if (-not ($lowMemory | Where-Object { $_.Area -eq 'Memory' })) {
    throw 'Falló la prueba: no se generó recomendación para memoria crítica.'
}

$lowDisk = Get-LwRecommendations -CpuLoadPct 2 -MemoryUsedPct 40 -AvailableMemoryMB 8000 -StartupCount 1 -Disks @(
    [pscustomobject]@{ Drive = 'C:'; FreePercent = 8 }
)
if (-not ($lowDisk | Where-Object { $_.Area -eq 'Storage' })) {
    throw 'Falló la prueba: no se generó recomendación para poco espacio libre.'
}

$healthy = Get-LwRecommendations -CpuLoadPct 4 -MemoryUsedPct 45 -AvailableMemoryMB 6000 -StartupCount 2 -Disks @(
    [pscustomobject]@{ Drive = 'C:'; FreePercent = 55 }
)
if ($healthy.Count -ne 1 -or $healthy[0].Area -ne 'Baseline') {
    throw 'Falló la prueba: una muestra sin alertas debe devolver la recomendación informativa.'
}

Write-Host 'Todas las pruebas smoke pasaron.' -ForegroundColor Green
