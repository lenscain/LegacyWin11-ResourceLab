#requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Audit', 'Monitor')]
    [string]$Mode = 'Audit',

    [string]$OutputDirectory = (Join-Path $PSScriptRoot 'reports'),

    [string]$ConfigPath = (Join-Path $PSScriptRoot 'config\default.json'),

    [ValidateRange(1, 15)]
    [int]$SampleSeconds = 2,

    [ValidateRange(1, 50)]
    [int]$Top = 15,

    [ValidateRange(10, 86400)]
    [int]$DurationSeconds = 300,

    [ValidateRange(1, 60)]
    [int]$IntervalSeconds = 5
)

$ErrorActionPreference = 'Stop'

if ($env:OS -ne 'Windows_NT') {
    throw 'LegacyWin ResourceLab requiere Windows 11/10. No se ha realizado ningún cambio.'
}

Import-Module (Join-Path $PSScriptRoot 'src\LegacyWin.Core.psm1') -Force

if (-not (Test-Path -LiteralPath $OutputDirectory)) {
    New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
}

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'

switch ($Mode) {
    'Audit' {
        Write-Host 'Recopilando inventario y una muestra breve de recursos...' -ForegroundColor Cyan
        $report = Invoke-LwAudit -SampleSeconds $SampleSeconds -Top $Top -ConfigPath $ConfigPath
        $jsonPath = Join-Path $OutputDirectory "LegacyWin-Audit-$timestamp.json"
        $cpuPath = Join-Path $OutputDirectory "LegacyWin-TopCPU-$timestamp.csv"
        $memoryPath = Join-Path $OutputDirectory "LegacyWin-TopMemory-$timestamp.csv"
        $startupPath = Join-Path $OutputDirectory "LegacyWin-Startup-$timestamp.csv"

        $report | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $jsonPath -Encoding UTF8
        @($report.ResourceSample.TopByCpu) | Export-Csv -LiteralPath $cpuPath -NoTypeInformation -Encoding UTF8
        @($report.ResourceSample.TopByMemory) | Export-Csv -LiteralPath $memoryPath -NoTypeInformation -Encoding UTF8
        @($report.StartupEntries) | Export-Csv -LiteralPath $startupPath -NoTypeInformation -Encoding UTF8

        Write-Host ''
        Write-Host 'Auditoría completada. No se modificó Windows.' -ForegroundColor Green
        Write-Host "JSON:      $jsonPath"
        Write-Host "Top CPU:   $cpuPath"
        Write-Host "Top RAM:   $memoryPath"
        Write-Host "Inicio:    $startupPath"
        Write-Host ''
        Write-Host 'Recomendaciones:' -ForegroundColor Cyan
        $report.Recommendations | Format-Table Priority, Area, Finding, Action -Wrap
    }

    'Monitor' {
        Write-Host "Monitorizando durante $DurationSeconds segundos (intervalo $IntervalSeconds s)..." -ForegroundColor Cyan
        $samples = Invoke-LwMonitor -DurationSeconds $DurationSeconds -IntervalSeconds $IntervalSeconds
        $csvPath = Join-Path $OutputDirectory "LegacyWin-Monitor-$timestamp.csv"
        $samples | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8
        Write-Host "Monitorización completada: $csvPath" -ForegroundColor Green
    }
}
