Set-StrictMode -Version Latest

function Test-LwWindows {
    [CmdletBinding()]
    param()

    return ($env:OS -eq 'Windows_NT')
}

function Get-LwHostInventory {
    [CmdletBinding()]
    param()

    if (-not (Test-LwWindows)) {
        throw 'LegacyWin ResourceLab solo puede recopilar inventario en Windows.'
    }

    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $cpu = @(Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop)
    $physicalMemory = @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction SilentlyContinue)
    $video = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue)
    $logicalDisks = @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction SilentlyContinue)

    $totalKb = [double]$os.TotalVisibleMemorySize
    $availableKb = [double]$os.FreePhysicalMemory
    $usedPct = if ($totalKb -gt 0) {
        [math]::Round((1 - ($availableKb / $totalKb)) * 100, 1)
    } else { $null }

    $memoryModules = @(
        foreach ($module in $physicalMemory) {
            $partNumber = if ($module.PartNumber) { ([string]$module.PartNumber).Trim() } else { $null }
            [pscustomobject]@{
                CapacityGB = [math]::Round(([double]$module.Capacity / 1GB), 2)
                SpeedMHz = $module.Speed
                ConfiguredSpeedMHz = $module.ConfiguredClockSpeed
                Manufacturer = $module.Manufacturer
                PartNumber = $partNumber
            }
        }
    )

    $diskInventory = @(
        foreach ($disk in $logicalDisks) {
            $size = [double]$disk.Size
            $free = [double]$disk.FreeSpace
            [pscustomobject]@{
                Drive = $disk.DeviceID
                VolumeName = $disk.VolumeName
                SizeGB = if ($size -gt 0) { [math]::Round($size / 1GB, 1) } else { $null }
                FreeGB = [math]::Round($free / 1GB, 1)
                FreePercent = if ($size -gt 0) { [math]::Round(($free / $size) * 100, 1) } else { $null }
            }
        }
    )

    $gpuInventory = @(
        foreach ($adapter in $video) {
            [pscustomobject]@{
                Name = $adapter.Name
                DriverVersion = $adapter.DriverVersion
                VideoProcessor = $adapter.VideoProcessor
                # Win32_VideoController.AdapterRAM is not a reliable VRAM source on every driver.
                AdapterRAMBytesReported = $adapter.AdapterRAM
                VRAMValueCaveat = 'Dato reportado por WMI; no debe tratarse como VRAM exacta.'
            }
        }
    )

    $activePowerPlan = 'No disponible'
    if (Get-Command powercfg.exe -ErrorAction SilentlyContinue) {
        $powerOutput = & powercfg.exe /getactivescheme 2>$null
        if ($LASTEXITCODE -eq 0 -and $powerOutput) {
            $activePowerPlan = ($powerOutput -join ' ').Trim()
        }
    }

    [pscustomobject]@{
        CapturedAt = (Get-Date).ToString('o')
        ComputerName = $env:COMPUTERNAME
        OperatingSystem = [pscustomobject]@{
            Caption = $os.Caption
            Version = $os.Version
            BuildNumber = $os.BuildNumber
            Architecture = $os.OSArchitecture
            LastBootUpTime = $os.LastBootUpTime
        }
        CPU = @(
            foreach ($processor in $cpu) {
                [pscustomobject]@{
                    Name = $processor.Name
                    Cores = $processor.NumberOfCores
                    LogicalProcessors = $processor.NumberOfLogicalProcessors
                    MaxClockMHz = $processor.MaxClockSpeed
                    CurrentClockMHz = $processor.CurrentClockSpeed
                    LoadPercentAtInventory = $processor.LoadPercentage
                }
            }
        )
        Memory = [pscustomobject]@{
            TotalGB = [math]::Round($totalKb / 1MB, 2)
            AvailableGB = [math]::Round($availableKb / 1MB, 2)
            UsedPercentAtInventory = $usedPct
            Modules = $memoryModules
        }
        GPUs = $gpuInventory
        FixedDisks = $diskInventory
        ActivePowerPlan = $activePowerPlan
    }
}

function Get-LwStartupEntries {
    [CmdletBinding()]
    param()

    if (-not (Test-LwWindows)) {
        throw 'El inventario de inicio solo está disponible en Windows.'
    }

    $entries = [System.Collections.Generic.List[object]]::new()
    $registryLocations = @(
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Scope = 'CurrentUser'; Type = 'Run' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce'; Scope = 'CurrentUser'; Type = 'RunOnce' },
        @{ Path = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'; Scope = 'LocalMachine'; Type = 'Run' },
        @{ Path = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\RunOnce'; Scope = 'LocalMachine'; Type = 'RunOnce' },
        @{ Path = 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Scope = 'LocalMachine32'; Type = 'Run' }
    )

    foreach ($location in $registryLocations) {
        if (Test-Path -LiteralPath $location.Path) {
            $properties = Get-ItemProperty -LiteralPath $location.Path -ErrorAction SilentlyContinue
            if ($null -ne $properties) {
                foreach ($property in $properties.PSObject.Properties) {
                    if ($property.Name -notlike 'PS*') {
                        $entries.Add([pscustomobject]@{
                            Name = $property.Name
                            Command = [string]$property.Value
                            Scope = $location.Scope
                            Source = $location.Type
                            State = 'Registry entry; enablement state may be controlled elsewhere'
                        })
                    }
                }
            }
        }
    }

    $startupFolders = @(
        @{ Path = [Environment]::GetFolderPath('Startup'); Scope = 'CurrentUser'; Source = 'StartupFolder' },
        @{ Path = [Environment]::GetFolderPath('CommonStartup'); Scope = 'AllUsers'; Source = 'CommonStartupFolder' }
    )

    foreach ($folder in $startupFolders) {
        if ($folder.Path -and (Test-Path -LiteralPath $folder.Path)) {
            foreach ($item in (Get-ChildItem -LiteralPath $folder.Path -Force -ErrorAction SilentlyContinue)) {
                $entries.Add([pscustomobject]@{
                    Name = $item.BaseName
                    Command = $item.FullName
                    Scope = $folder.Scope
                    Source = $folder.Source
                    State = 'Startup-folder item; shortcut target not resolved'
                })
            }
        }
    }

    return @($entries | Sort-Object Scope, Source, Name -Unique)
}

function Get-LwResourceSample {
    [CmdletBinding()]
    param(
        [ValidateRange(1, 15)]
        [int]$SampleSeconds = 2,
        [ValidateRange(1, 50)]
        [int]$Top = 15
    )

    if (-not (Test-LwWindows)) {
        throw 'La medición de recursos solo está disponible en Windows.'
    }

    $logicalProcessors = [int](Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop).NumberOfLogicalProcessors
    if ($logicalProcessors -lt 1) { $logicalProcessors = 1 }

    $before = @{}
    foreach ($process in (Get-Process -ErrorAction SilentlyContinue)) {
        try {
            if ($null -ne $process.CPU) { $before[[int]$process.Id] = [double]$process.CPU }
        } catch { }
    }

    $started = Get-Date
    Start-Sleep -Seconds $SampleSeconds
    $ended = Get-Date
    $elapsed = [math]::Max(0.1, ($ended - $started).TotalSeconds)

    $afterProcesses = @(Get-Process -ErrorAction SilentlyContinue)
    $processRows = @(
        foreach ($process in $afterProcesses) {
            $cpuPercent = 0.0
            $cpuTotalSeconds = $null
            try {
                if ($null -ne $process.CPU) {
                    $cpuTotalSeconds = [math]::Round([double]$process.CPU, 1)
                    if ($before.ContainsKey([int]$process.Id)) {
                        $delta = [math]::Max(0, ([double]$process.CPU - $before[[int]$process.Id]))
                        $cpuPercent = [math]::Round(($delta / $elapsed / $logicalProcessors) * 100, 2)
                    }
                }
            } catch { }

            [pscustomobject]@{
                ProcessName = $process.ProcessName
                Id = $process.Id
                CpuPercentOfTotalSystem = $cpuPercent
                WorkingSetMB = [math]::Round(([double]$process.WorkingSet64 / 1MB), 1)
                PrivateMemoryMB = [math]::Round(([double]$process.PrivateMemorySize64 / 1MB), 1)
                TotalCpuSeconds = $cpuTotalSeconds
            }
        }
    )

    $cpuInfo = @(Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop)
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $totalKb = [double]$os.TotalVisibleMemorySize
    $availableKb = [double]$os.FreePhysicalMemory
    $memoryUsedPct = if ($totalKb -gt 0) { [math]::Round((1 - ($availableKb / $totalKb)) * 100, 1) } else { $null }

    [pscustomobject]@{
        StartedAt = $started.ToString('o')
        EndedAt = $ended.ToString('o')
        ElapsedSeconds = [math]::Round($elapsed, 2)
        CpuLoadPercent = if ($cpuInfo.Count -gt 0) {
            [math]::Round((($cpuInfo | Measure-Object -Property LoadPercentage -Average).Average), 1)
        } else { $null }
        MemoryUsedPercent = $memoryUsedPct
        AvailableMemoryMB = [math]::Round($availableKb / 1KB, 0)
        ProcessCount = $afterProcesses.Count
        TopByCpu = @($processRows | Sort-Object CpuPercentOfTotalSystem -Descending | Select-Object -First $Top)
        TopByMemory = @($processRows | Sort-Object WorkingSetMB -Descending | Select-Object -First $Top)
    }
}

function Get-LwQuickSample {
    [CmdletBinding()]
    param()

    $processors = @(Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop)
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $totalKb = [double]$os.TotalVisibleMemorySize
    $availableKb = [double]$os.FreePhysicalMemory

    [pscustomobject]@{
        Timestamp = (Get-Date).ToString('o')
        CpuLoadPercent = if ($processors.Count -gt 0) {
            [math]::Round((($processors | Measure-Object -Property LoadPercentage -Average).Average), 1)
        } else { $null }
        MemoryUsedPercent = if ($totalKb -gt 0) { [math]::Round((1 - ($availableKb / $totalKb)) * 100, 1) } else { $null }
        AvailableMemoryMB = [math]::Round($availableKb / 1KB, 0)
        ProcessCount = (Get-Process -ErrorAction SilentlyContinue).Count
    }
}

function Get-LwRecommendations {
    [CmdletBinding()]
    param(
        [AllowNull()][Nullable[double]]$CpuLoadPct,
        [AllowNull()][Nullable[double]]$MemoryUsedPct,
        [AllowNull()][Nullable[double]]$AvailableMemoryMB,
        [int]$StartupCount = 0,
        [object[]]$Disks = @(),
        [ValidateRange(1, 100)][double]$CpuReviewPercent = 30,
        [ValidateRange(1, 100)][double]$MemoryReviewPercent = 85,
        [ValidateRange(128, 65536)][double]$AvailableMemoryReviewMB = 1536,
        [ValidateRange(0, 100)][int]$StartupReviewCount = 8,
        [ValidateRange(1, 100)][double]$DiskFreeReviewPercent = 15
    )

    $recommendations = [System.Collections.Generic.List[object]]::new()

    if ($null -ne $CpuLoadPct -and $CpuLoadPct -ge $CpuReviewPercent) {
        $recommendations.Add([pscustomobject]@{
            Priority = 'Review'
            Area = 'CPU'
            Finding = "La carga media observada fue $CpuLoadPct%."
            Action = 'Repite la medición con el escritorio en reposo y revisa TopByCpu. No finalices procesos del sistema automáticamente.'
        })
    }

    if (($null -ne $MemoryUsedPct -and $MemoryUsedPct -ge $MemoryReviewPercent) -or ($null -ne $AvailableMemoryMB -and $AvailableMemoryMB -lt $AvailableMemoryReviewMB)) {
        $recommendations.Add([pscustomobject]@{
            Priority = 'High'
            Area = 'Memory'
            Finding = "Memoria usada: $MemoryUsedPct%; disponible: $AvailableMemoryMB MB."
            Action = 'Identifica los procesos con mayor WorkingSetMB/PrivateMemoryMB y comprueba si el uso elevado persiste. No desactives el archivo de paginación.'
        })
    }

    if ($StartupCount -gt $StartupReviewCount) {
        $recommendations.Add([pscustomobject]@{
            Priority = 'Review'
            Area = 'Startup'
            Finding = "Se detectaron $StartupCount entradas de inicio en las ubicaciones inspeccionadas."
            Action = 'Revisa cuáles necesitas al iniciar Windows. Deshabilita solo aplicaciones identificadas y conserva las necesarias para audio, red, GPU, periféricos y seguridad.'
        })
    }

    foreach ($disk in $Disks) {
        if ($null -ne $disk.FreePercent -and [double]$disk.FreePercent -lt $DiskFreeReviewPercent) {
            $recommendations.Add([pscustomobject]@{
                Priority = 'Review'
                Area = 'Storage'
                Finding = "$($disk.Drive) tiene $($disk.FreePercent)% de espacio libre."
                Action = 'Libera espacio usando Configuración > Sistema > Almacenamiento y revisa el espacio antes de cambiar archivos del sistema.'
            })
        }
    }

    if ($recommendations.Count -eq 0) {
        $recommendations.Add([pscustomobject]@{
            Priority = 'Info'
            Area = 'Baseline'
            Finding = 'No se activaron los umbrales básicos en esta captura.'
            Action = 'Compara varias capturas tomadas bajo la misma carga. Una sola muestra no demuestra que el sistema esté optimizado.'
        })
    }

    return @($recommendations)
}

function Invoke-LwAudit {
    [CmdletBinding()]
    param(
        [ValidateRange(1, 15)][int]$SampleSeconds = 2,
        [ValidateRange(1, 50)][int]$Top = 15,
        [string]$ConfigPath = (Join-Path (Split-Path -Parent $PSScriptRoot) 'config\default.json')
    )

    $config = $null
    if (Test-Path -LiteralPath $ConfigPath) {
        try {
            $config = Get-Content -LiteralPath $ConfigPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        } catch {
            throw "No se pudo leer la configuración '$ConfigPath': $($_.Exception.Message)"
        }
    }

    $hostInventory = Get-LwHostInventory
    $resourceSample = Get-LwResourceSample -SampleSeconds $SampleSeconds -Top $Top
    $startupEntries = @(Get-LwStartupEntries)
    $recommendations = Get-LwRecommendations `
        -CpuLoadPct $resourceSample.CpuLoadPercent `
        -MemoryUsedPct $resourceSample.MemoryUsedPercent `
        -AvailableMemoryMB $resourceSample.AvailableMemoryMB `
        -StartupCount $startupEntries.Count `
        -Disks $hostInventory.FixedDisks `
        -CpuReviewPercent $(if ($config -and $config.thresholds.cpuReviewPercent) { [double]$config.thresholds.cpuReviewPercent } else { 30 }) `
        -MemoryReviewPercent $(if ($config -and $config.thresholds.memoryReviewPercent) { [double]$config.thresholds.memoryReviewPercent } else { 85 }) `
        -AvailableMemoryReviewMB $(if ($config -and $config.thresholds.availableMemoryReviewMB) { [double]$config.thresholds.availableMemoryReviewMB } else { 1536 }) `
        -StartupReviewCount $(if ($config -and $config.thresholds.startupEntriesReviewCount -ge 0) { [int]$config.thresholds.startupEntriesReviewCount } else { 8 }) `
        -DiskFreeReviewPercent $(if ($config -and $config.thresholds.diskFreeReviewPercent) { [double]$config.thresholds.diskFreeReviewPercent } else { 15 })

    [pscustomobject]@{
        SchemaVersion = '1.0'
        Project = 'LegacyWin11-ResourceLab'
        GeneratedAt = (Get-Date).ToString('o')
        Host = $hostInventory
        ResourceSample = $resourceSample
        StartupEntries = $startupEntries
        Recommendations = $recommendations
        Safety = [pscustomobject]@{
            Mode = 'ReadOnly'
            ServicesChanged = $false
            RegistryChanged = $false
            PowerPlanChanged = $false
            ProcessesStopped = $false
        }
    }
}

function Invoke-LwMonitor {
    [CmdletBinding()]
    param(
        [ValidateRange(10, 86400)][int]$DurationSeconds = 300,
        [ValidateRange(1, 60)][int]$IntervalSeconds = 5
    )

    if (-not (Test-LwWindows)) {
        throw 'La monitorización solo está disponible en Windows.'
    }

    $samples = [System.Collections.Generic.List[object]]::new()
    $stopAt = (Get-Date).AddSeconds($DurationSeconds)
    while ((Get-Date) -lt $stopAt) {
        $samples.Add((Get-LwQuickSample))
        $remaining = ($stopAt - (Get-Date)).TotalSeconds
        if ($remaining -gt 0) {
            Start-Sleep -Seconds ([math]::Min($IntervalSeconds, [math]::Ceiling($remaining)))
        }
    }

    return $samples.ToArray()
}

Export-ModuleMember -Function Test-LwWindows, Get-LwHostInventory, Get-LwStartupEntries, Get-LwResourceSample, Get-LwQuickSample, Get-LwRecommendations, Invoke-LwAudit, Invoke-LwMonitor
