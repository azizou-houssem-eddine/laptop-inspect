function Get-SystemIdentity {
    $cs   = Invoke-SafeCim -ClassName 'Win32_ComputerSystem' | Select-Object -First 1
    $csp  = Invoke-SafeCim -ClassName 'Win32_ComputerSystemProduct' | Select-Object -First 1
    $bios = Invoke-SafeCim -ClassName 'Win32_BIOS' | Select-Object -First 1
    $bb   = Invoke-SafeCim -ClassName 'Win32_BaseBoard' | Select-Object -First 1
    $enc  = Invoke-SafeCim -ClassName 'Win32_SystemEnclosure' | Select-Object -First 1
    $os   = Invoke-SafeCim -ClassName 'Win32_OperatingSystem' | Select-Object -First 1

    $chassisTypes = @()
    if ($enc -and $enc.ChassisTypes) { $chassisTypes = @($enc.ChassisTypes | ForEach-Object { [int]$_ }) }
    $laptopCodes = @(8, 9, 10, 11, 14, 30, 31, 32)
    $isLaptop = $false
    foreach ($c in $chassisTypes) {
        if ($laptopCodes -contains $c) { $isLaptop = $true; break }
    }
    $hasKnownChassis = (@($chassisTypes | Where-Object { $_ -notin @(1, 2) }).Count -gt 0)
    if (-not $isLaptop -and -not $hasKnownChassis -and $cs -and $cs.PCSystemType -eq 2) { $isLaptop = $true }

    $chassisLabel = if ($isLaptop) { 'Laptop / Portable' } elseif ($chassisTypes.Count -gt 0) { "Chassis ($($chassisTypes -join ','))" } else { 'Unknown' }

    $biosDate = ''
    if ($bios -and $bios.ReleaseDate) {
        try { $biosDate = ([datetime]$bios.ReleaseDate).ToString('yyyy-MM-dd') } catch { $biosDate = [string]$bios.ReleaseDate }
    }
    $osInstall = ''
    $uptimeHours = $null
    if ($os) {
        if ($os.InstallDate) {
            try { $osInstall = ([datetime]$os.InstallDate).ToString('yyyy-MM-dd') } catch { $osInstall = [string]$os.InstallDate }
        }
        if ($os.LastBootUpTime) {
            try { $uptimeHours = [Math]::Round(((Get-Date) - ([datetime]$os.LastBootUpTime)).TotalHours, 1) } catch {}
        }
    }

    return [PSCustomObject]@{
        Manufacturer    = if ($cs) { [string]$cs.Manufacturer } else { 'Unknown' }
        Model           = if ($cs) { [string]$cs.Model } else { 'Unknown' }
        SystemSku       = if ($cs) { [string]$cs.SystemSKUNumber } else { '' }
        ProductVersion  = if ($csp) { [string]$csp.Version } else { '' }
        Uuid            = if ($csp) { [string]$csp.UUID } else { '' }
        SerialNumber    = if ($bios -and -not [string]::IsNullOrWhiteSpace($bios.SerialNumber)) { [string]$bios.SerialNumber } elseif ($csp) { [string]$csp.IdentifyingNumber } else { 'Unknown' }
        BiosVendor      = if ($bios) { [string]$bios.Manufacturer } else { '' }
        BiosVersion     = if ($bios) { [string]$bios.SMBIOSBIOSVersion } else { '' }
        BiosDate        = $biosDate
        BaseBoard       = if ($bb) { ("{0} {1}" -f $bb.Manufacturer, $bb.Product).Trim() } else { '' }
        ChassisType     = $chassisLabel
        IsLaptop        = $isLaptop
        OsCaption       = if ($os) { [string]$os.Caption } else { 'Windows' }
        OsVersion       = if ($os) { [string]$os.Version } else { '' }
        OsBuild         = if ($os) { [string]$os.BuildNumber } else { '' }
        OsArchitecture  = if ($os) { [string]$os.OSArchitecture } else { '' }
        OsInstallDate   = $osInstall
        UptimeHours     = $uptimeHours
        ComputerName    = $env:COMPUTERNAME
    }
}

function Get-CpuTempCelsius {
    try {
        $zones = Invoke-SafeCim -Namespace 'root\wmi' -ClassName 'MSAcpi_ThermalZoneTemperature'
        $valid = @()
        foreach ($z in $zones) {
            if ($z.CurrentTemperature) {
                $c = ($z.CurrentTemperature / 10.0) - 273.15
                if ($c -ge 20.0 -and $c -le 120.0) { $valid += $c }
            }
        }
        if ($valid.Count -gt 0) {
            return [Math]::Round(($valid | Measure-Object -Maximum).Maximum, 1)
        }
    } catch {}

    try {
        $perfZones = Invoke-SafeCim -ClassName 'Win32_PerfFormattedData_Counters_ThermalZoneInformation'
        $valid2 = @()
        foreach ($pz in $perfZones) {
            if ($pz.Temperature -and $pz.Temperature -gt 200) {
                $c = $pz.Temperature - 273.15
                if ($c -ge 20.0 -and $c -le 120.0) { $valid2 += $c }
            }
        }
        if ($valid2.Count -gt 0) {
            return [Math]::Round(($valid2 | Measure-Object -Maximum).Maximum, 1)
        }
    } catch {}

    return $null
}

function Get-NvidiaTempQuick {
    param([string]$NvidiaSmiPath)
    if ([string]::IsNullOrWhiteSpace($NvidiaSmiPath) -or -not (Test-Path -LiteralPath $NvidiaSmiPath)) {
        return $null
    }
    try {
        $out = & $NvidiaSmiPath --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>$null
        if ($out -and $out[0] -match '^\s*(\d+(\.\d+)?)') {
            return [double]$matches[1]
        }
    } catch {}
    return $null
}

function Get-BatteryLiveSample {
    $online = $null
    $voltMv = $null
    try {
        $bs = Invoke-SafeCim -Namespace 'root\wmi' -ClassName 'BatteryStatus' | Sort-Object InstanceName | Select-Object -First 1
        if ($bs) {
            $online = [bool]$bs.PowerOnline
            if ($bs.Voltage -ge 2500 -and $bs.Voltage -le 30000) { $voltMv = [int]$bs.Voltage }
        }
    } catch {}
    if ($null -eq $online) {
        $wb = Invoke-SafeCim -ClassName 'Win32_Battery' | Sort-Object DeviceID | Select-Object -First 1
        if ($wb) {
            $online = ($wb.BatteryStatus -in @(2, 3, 6, 7, 8, 9))
        }
    }
    return [PSCustomObject]@{
        PowerOnline = $online
        VoltageMv   = $voltMv
    }
}

function Get-CpuAndThermalTest {
    param(
        [int]$StressSeconds = 10,
        [string]$NvidiaSmiPath = ''
    )

    $procs = @(Invoke-SafeCim -ClassName 'Win32_Processor')
    $p0 = $procs | Select-Object -First 1
    $totalCores = 0
    $totalLogical = 0
    foreach ($p in $procs) {
        $totalCores += [int]$p.NumberOfCores
        $totalLogical += [int]$p.NumberOfLogicalProcessors
    }
    if ($totalLogical -le 0) { $totalLogical = [Environment]::ProcessorCount }

    $idleTemp = Get-CpuTempCelsius
    $loadSamples = @()

    $verificationPassed = $true
    $intOpsPerSec = 0
    $fpOpsPerSec = 0
    $peakTemp = $idleTemp
    $peakGpuTemp = Get-NvidiaTempQuick -NvidiaSmiPath $NvidiaSmiPath
    $avgClockPct = $null
    $thermalStatus = if ($null -eq $idleTemp) { 'UNAVAILABLE' } else { 'PASS' }
    $throttlingSuspected = $false
    $stressSkipped = ($StressSeconds -le 0)

    if (-not $stressSkipped) {
        # Precompute exact verification digests on main thread
        $seedBytes = [System.Text.Encoding]::ASCII.GetBytes('LaptopInspect-Verify-Seed-2026')
        $shaInit = [System.Security.Cryptography.SHA256]::Create()
        $buf = $seedBytes
        for ($r = 0; $r -lt 200; $r++) { $buf = $shaInit.ComputeHash($buf) }
        $expectedHash = [BitConverter]::ToString($buf)
        $shaInit.Dispose()

        $expectedFp = 0.0
        for ($k = 1; $k -le 1500; $k++) {
            $expectedFp += [Math]::Sqrt($k * 1.37) * [Math]::Sin($k * 0.017) + [Math]::Cos($k * 0.013)
        }

        $workerScript = {
            param($DurationSec, $ExpHash, $ExpFp)
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            $sha = [System.Security.Cryptography.SHA256]::Create()
            $seed = [System.Text.Encoding]::ASCII.GetBytes('LaptopInspect-Verify-Seed-2026')
            $intBlocks = 0L
            $fpBlocks = 0L
            $ok = $true
            try {
                while ($sw.Elapsed.TotalSeconds -lt $DurationSec) {
                    $b = $seed
                    for ($r = 0; $r -lt 200; $r++) { $b = $sha.ComputeHash($b) }
                    if ([BitConverter]::ToString($b) -ne $ExpHash) { $ok = $false; break }
                    $intBlocks++

                    $fp = 0.0
                    for ($k = 1; $k -le 1500; $k++) {
                        $fp += [Math]::Sqrt($k * 1.37) * [Math]::Sin($k * 0.017) + [Math]::Cos($k * 0.013)
                    }
                    if ([Math]::Abs($fp - $ExpFp) -gt 1e-6) { $ok = $false; break }
                    $fpBlocks++
                }
            } finally {
                $sha.Dispose()
                $sw.Stop()
            }
            return [PSCustomObject]@{
                Ok        = $ok
                IntOps    = ($intBlocks * 200)
                FpOps     = ($fpBlocks * 1500)
                ElapsedMs = $sw.Elapsed.TotalMilliseconds
            }
        }

        $pool = [RunspaceFactory]::CreateRunspacePool(1, $totalLogical)
        $pool.Open()
        $handles = @()
        try {
            for ($w = 0; $w -lt $totalLogical; $w++) {
                $ps = [PowerShell]::Create()
                $ps.RunspacePool = $pool
                [void]$ps.AddScript($workerScript).AddArgument($StressSeconds).AddArgument($expectedHash).AddArgument($expectedFp)
                $async = $ps.BeginInvoke()
                $handles += [PSCustomObject]@{ Ps = $ps; Async = $async }
            }

            $clockSamples = @()
            $monitorSw = [System.Diagnostics.Stopwatch]::StartNew()
            while ($monitorSw.Elapsed.TotalSeconds -lt ($StressSeconds + 0.3)) {
                $allDone = $true
                foreach ($h in $handles) {
                    if (-not $h.Async.IsCompleted) { $allDone = $false; break }
                }
                if ($allDone) { break }

                $tNow = Get-CpuTempCelsius
                if ($null -ne $tNow) {
                    if ($null -eq $peakTemp -or $tNow -gt $peakTemp) { $peakTemp = $tNow }
                }
                $gNow = Get-NvidiaTempQuick -NvidiaSmiPath $NvidiaSmiPath
                if ($null -ne $gNow) {
                    if ($null -eq $peakGpuTemp -or $gNow -gt $peakGpuTemp) { $peakGpuTemp = $gNow }
                }
                try {
                    $cPerf = (Get-Counter '\Processor Information(_Total)\% Processor Performance' -ErrorAction Stop).CounterSamples[0].CookedValue
                    if ($cPerf -gt 0) { $clockSamples += [Math]::Round($cPerf, 1) }
                } catch {}

                $batNow = Get-BatteryLiveSample
                $loadSamples += [PSCustomObject]@{
                    Second      = [Math]::Round($monitorSw.Elapsed.TotalSeconds, 1)
                    TempC       = $tNow
                    GpuTempC    = $gNow
                    PowerOnline = $batNow.PowerOnline
                    VoltageMv   = $batNow.VoltageMv
                }

                Start-Sleep -Milliseconds 1000
            }
            $monitorSw.Stop()

            $totalInt = 0L
            $totalFp = 0L
            foreach ($h in $handles) {
                try {
                    $res = $h.Ps.EndInvoke($h.Async)
                    foreach ($r in $res) {
                        if (-not $r.Ok) { $verificationPassed = $false }
                        $totalInt += [long]$r.IntOps
                        $totalFp  += [long]$r.FpOps
                    }
                } catch {
                    # Ignore worker collection issue
                } finally {
                    $h.Ps.Dispose()
                }
            }

            $intOpsPerSec = [int][Math]::Round($totalInt / [double]$StressSeconds)
            $fpOpsPerSec  = [int][Math]::Round($totalFp / [double]$StressSeconds)
            if ($clockSamples.Count -gt 0) {
                $avgClockPct = [Math]::Round(($clockSamples | Measure-Object -Average).Average, 1)
            }
            $stuckStaticSensor = ($null -ne $peakTemp -and $null -ne $idleTemp -and $peakTemp -eq $idleTemp -and $idleTemp -ge 90.0)
            if ($null -ne $peakTemp -and -not $stuckStaticSensor -and ($peakTemp -ge 98.0 -or ($peakTemp -ge 92.0 -and $null -ne $avgClockPct -and $avgClockPct -lt 85.0))) {
                $throttlingSuspected = $true
                $thermalStatus = 'WARN'
            } elseif ($null -ne $peakTemp -and -not $stuckStaticSensor) {
                $thermalStatus = 'PASS'
            } else {
                $thermalStatus = 'UNAVAILABLE'
            }
        } finally {
            $pool.Close()
            $pool.Dispose()
        }
    }

    return [PSCustomObject]@{
        CpuName              = if ($p0) { ([string]$p0.Name).Trim() } else { 'Unknown CPU' }
        Manufacturer         = if ($p0) { [string]$p0.Manufacturer } else { '' }
        Socket               = if ($p0) { [string]$p0.SocketDesignation } else { '' }
        PhysicalCores        = $totalCores
        LogicalProcessors    = $totalLogical
        MaxClockMHz          = if ($p0) { [int]$p0.MaxClockSpeed } else { 0 }
        L2CacheKB            = if ($p0) { [int]$p0.L2CacheSize } else { 0 }
        L3CacheKB            = if ($p0) { [int]$p0.L3CacheSize } else { 0 }
        VirtualizationReady  = if ($p0) { [bool]$p0.VirtualizationFirmwareEnabled } else { $false }
        StressSkipped        = $stressSkipped
        StressSeconds        = $StressSeconds
        VerificationPassed   = $verificationPassed
        IntOpsPerSec         = $intOpsPerSec
        FpOpsPerSec          = $fpOpsPerSec
        IdleTempC            = $idleTemp
        PeakTempC            = $peakTemp
        PeakGpuTempC         = $peakGpuTemp
        AvgClockPerfPct      = $avgClockPct
        ThermalStatus        = $thermalStatus
        ThrottlingSuspected  = $throttlingSuspected
        LoadSamples          = @($loadSamples)
    }
}

function Get-NvidiaTelemetryQuick {
    param([string]$NvidiaSmiPath)
    if ([string]::IsNullOrWhiteSpace($NvidiaSmiPath) -or -not (Test-Path -LiteralPath $NvidiaSmiPath)) {
        return $null
    }
    try {
        $out = & $NvidiaSmiPath --query-gpu=temperature.gpu,power.draw --format=csv,noheader,nounits 2>$null
        if ($out -and $out[0]) {
            $parts = ($out[0].ToString()) -split ',\s*'
            $tVal = if ($parts.Count -ge 1 -and $parts[0] -match '^\s*(\d+(\.\d+)?)') { [double]$matches[1] } else { $null }
            $pVal = if ($parts.Count -ge 2 -and $parts[1] -match '^\s*(\d+(\.\d+)?)') { [Math]::Round([double]$matches[1], 1) } else { $null }
            return [PSCustomObject]@{ TempC = $tVal; PowerDrawW = $pVal }
        }
    } catch {}
    return $null
}

function Get-ThermalSoakSample {
    param(
        [double]$ElapsedSec = 0.0,
        [string]$NvidiaSmiPath = ''
    )

    $cpuTemp = Get-CpuTempCelsius
    $nv = Get-NvidiaTelemetryQuick -NvidiaSmiPath $NvidiaSmiPath
    $gpuTemp = if ($nv) { $nv.TempC } else { $null }
    $gpuWatts = if ($nv) { $nv.PowerDrawW } else { $null }

    $clkPct = $null
    try {
        $cVal = (Get-Counter '\Processor Information(_Total)\% Processor Performance' -ErrorAction Stop).CounterSamples[0].CookedValue
        if ($cVal -gt 0) { $clkPct = [Math]::Round($cVal, 1) }
    } catch {}

    $batNow = Get-BatteryLiveSample

    return [PSCustomObject]@{
        Timestamp    = (Get-Date).ToString('HH:mm:ss')
        ElapsedSec   = [Math]::Round($ElapsedSec, 1)
        CpuTempC     = $cpuTemp
        GpuTempC     = $gpuTemp
        GpuPowerW    = $gpuWatts
        ClockPerfPct = $clkPct
        PowerOnline  = $batNow.PowerOnline
        VoltageMv    = $batNow.VoltageMv
    }
}

function Measure-ThermalSoakSummary {
    param(
        [array]$Samples = @(),
        $IdleTempC = $null,
        [bool]$VerificationPassed = $true,
        [string]$StopReason = 'Completed'
    )

    $arr = @($Samples | Where-Object { $null -ne $_ })
    if ($arr.Count -eq 0) {
        return [PSCustomObject]@{
            Status             = if (-not $VerificationPassed) { 'FAIL' } else { 'UNAVAILABLE' }
            StopReason         = $StopReason
            SampleCount        = 0
            ElapsedSeconds     = 0
            VerificationPassed = $VerificationPassed
            IdleTempC          = $IdleTempC
            PeakTempC          = $null
            SteadyStateTempC   = $null
            TempRiseC          = $null
            PeakGpuTempC       = $null
            AvgGpuPowerW       = $null
            PeakClockPerfPct   = $null
            SteadyClockPerfPct = $null
            MinClockPerfPct    = $null
            ClockDropPct       = 0.0
            ThrottlingDetected = $false
            ThrottleReason     = ''
        }
    }

    $elapsedSec = [int][Math]::Round([Math]::Max(0.0, ([double]$arr[$arr.Count - 1].ElapsedSec - [double]$arr[0].ElapsedSec)))
    $tailCount = [Math]::Max(1, [int][Math]::Ceiling($arr.Count * 0.25))
    $tailSamples = @($arr | Select-Object -Last $tailCount)

    $cpuTemps = @($arr | Where-Object { $null -ne $_.CpuTempC } | Select-Object -ExpandProperty CpuTempC)
    $tailCpuTemps = @($tailSamples | Where-Object { $null -ne $_.CpuTempC } | Select-Object -ExpandProperty CpuTempC)
    $peakTemp = if ($cpuTemps.Count -gt 0) { [Math]::Round(($cpuTemps | Measure-Object -Maximum).Maximum, 1) } else { $null }
    $steadyTemp = if ($tailCpuTemps.Count -gt 0) { [Math]::Round(($tailCpuTemps | Measure-Object -Average).Average, 1) } else { $peakTemp }
    $tempRise = if ($null -ne $peakTemp -and $null -ne $IdleTempC) { [Math]::Round($peakTemp - [double]$IdleTempC, 1) } else { $null }

    $gpuTemps = @($arr | Where-Object { $null -ne $_.GpuTempC } | Select-Object -ExpandProperty GpuTempC)
    $gpuWatts = @($arr | Where-Object { $null -ne $_.GpuPowerW -and $_.GpuPowerW -gt 0 } | Select-Object -ExpandProperty GpuPowerW)
    $peakGpuTemp = if ($gpuTemps.Count -gt 0) { [Math]::Round(($gpuTemps | Measure-Object -Maximum).Maximum, 1) } else { $null }
    $avgGpuWatts = if ($gpuWatts.Count -gt 0) { [Math]::Round(($gpuWatts | Measure-Object -Average).Average, 1) } else { $null }

    $clks = @($arr | Where-Object { $null -ne $_.ClockPerfPct -and $_.ClockPerfPct -gt 0 } | Select-Object -ExpandProperty ClockPerfPct)
    $tailClks = @($tailSamples | Where-Object { $null -ne $_.ClockPerfPct -and $_.ClockPerfPct -gt 0 } | Select-Object -ExpandProperty ClockPerfPct)
    $peakClk = if ($clks.Count -gt 0) { [Math]::Round(($clks | Measure-Object -Maximum).Maximum, 1) } else { $null }
    $minClk = if ($clks.Count -gt 0) { [Math]::Round(($clks | Measure-Object -Minimum).Minimum, 1) } else { $null }
    $steadyClk = if ($tailClks.Count -gt 0) { [Math]::Round(($tailClks | Measure-Object -Average).Average, 1) } else { $null }
    $clkDrop = if ($null -ne $peakClk -and $null -ne $steadyClk -and $peakClk -gt $steadyClk) {
        [Math]::Round($peakClk - $steadyClk, 1)
    } else { 0.0 }

    $stuckSensor = ($null -ne $peakTemp -and $null -ne $IdleTempC -and $peakTemp -eq [double]$IdleTempC -and [double]$IdleTempC -ge 90.0)
    $throttling = $false
    $reasons = @()
    if (-not $stuckSensor) {
        if ($null -ne $steadyTemp -and $steadyTemp -ge 95.0) {
            $throttling = $true
            $reasons += ("Sustained CPU temp {0}C" -f $steadyTemp)
        } elseif ($null -ne $peakTemp -and $peakTemp -ge 92.0 -and $null -ne $steadyClk -and $steadyClk -lt 80.0) {
            $throttling = $true
            $reasons += ("CPU {0}C with clock drop to {1}%" -f $peakTemp, $steadyClk)
        }
    }
    if ($null -ne $peakClk -and $peakClk -ge 90.0 -and $null -ne $steadyClk -and $steadyClk -gt 0 -and $clkDrop -ge 25.0) {
        $throttling = $true
        $reasons += ("Clock fell {0}% ({1}% -> {2}%)" -f $clkDrop, $peakClk, $steadyClk)
    }
    if ($null -ne $peakGpuTemp -and $peakGpuTemp -ge 90.0) {
        $throttling = $true
        $reasons += ("dGPU peak {0}C" -f $peakGpuTemp)
    }

    $hasAnyMetric = ($null -ne $peakTemp -and -not $stuckSensor) -or ($null -ne $peakGpuTemp) -or ($null -ne $peakClk)
    $status = if (-not $VerificationPassed) {
        'FAIL'
    } elseif ($throttling) {
        'WARN'
    } elseif ($hasAnyMetric) {
        'PASS'
    } else {
        'UNAVAILABLE'
    }

    return [PSCustomObject]@{
        Status             = $status
        StopReason         = $StopReason
        SampleCount        = $arr.Count
        ElapsedSeconds     = $elapsedSec
        VerificationPassed = $VerificationPassed
        IdleTempC          = $IdleTempC
        PeakTempC          = if ($stuckSensor) { $null } else { $peakTemp }
        SteadyStateTempC   = if ($stuckSensor) { $null } else { $steadyTemp }
        TempRiseC          = if ($stuckSensor) { $null } else { $tempRise }
        PeakGpuTempC       = $peakGpuTemp
        AvgGpuPowerW       = $avgGpuWatts
        PeakClockPerfPct   = $peakClk
        SteadyClockPerfPct = $steadyClk
        MinClockPerfPct    = $minClk
        ClockDropPct       = $clkDrop
        ThrottlingDetected = $throttling
        ThrottleReason     = ($reasons -join '; ')
    }
}

function Invoke-HeavyThermalStressTest {
    param(
        [int]$Seconds = 60,
        [string]$NvidiaSmiPath = '',
        [hashtable]$ProgressState = $null,
        [switch]$ConsoleLive
    )

    if ($Seconds -lt 10) { $Seconds = 10 }
    if ($Seconds -gt 600) { $Seconds = 600 }
    if ([string]::IsNullOrWhiteSpace($NvidiaSmiPath) -and (Get-Command -Name 'Find-NvidiaSmiPath' -ErrorAction SilentlyContinue)) {
        $NvidiaSmiPath = Find-NvidiaSmiPath
    }

    $threads = [Math]::Max(1, [Environment]::ProcessorCount)
    $idleTemp = Get-CpuTempCelsius

    $seedBytes = [System.Text.Encoding]::ASCII.GetBytes('LaptopInspect-ThermalSoak-2026')
    $shaInit = [System.Security.Cryptography.SHA256]::Create()
    $buf = $seedBytes
    for ($r = 0; $r -lt 200; $r++) { $buf = $shaInit.ComputeHash($buf) }
    $expectedHash = [BitConverter]::ToString($buf)
    $shaInit.Dispose()

    $expectedFp = 0.0
    for ($k = 1; $k -le 1500; $k++) {
        $expectedFp += [Math]::Sqrt($k * 1.37) * [Math]::Sin($k * 0.017) + [Math]::Cos($k * 0.013)
    }

    $ctrl = [hashtable]::Synchronized(@{ Stop = $false })
    $samples = New-Object System.Collections.ArrayList
    $stopReason = 'Completed'
    $verificationPassed = $true

    if ($ProgressState) {
        $ProgressState.Running = $true
        $ProgressState.State = 'Running'
        $ProgressState.TargetSeconds = $Seconds
        $ProgressState.ElapsedSeconds = 0
        $ProgressState.RemainingSeconds = $Seconds
        $ProgressState.CancelRequested = $false
        $ProgressState.IdleTempC = $idleTemp
        $ProgressState.CurrentSample = $null
        $ProgressState.Summary = $null
        $ProgressState.Samples.Clear()
    }

    $workerScript = {
        param($Ctrl, $ExpHash, $ExpFp)
        $sha = [System.Security.Cryptography.SHA256]::Create()
        $seed = [System.Text.Encoding]::ASCII.GetBytes('LaptopInspect-ThermalSoak-2026')
        $mem = New-Object byte[] (8MB)
        $ok = $true
        $iter = 0
        try {
            while (-not $Ctrl.Stop) {
                $b = $seed
                for ($r = 0; $r -lt 200; $r++) { $b = $sha.ComputeHash($b) }
                if ([BitConverter]::ToString($b) -ne $ExpHash) { $ok = $false; break }

                $fp = 0.0
                for ($k = 1; $k -le 1500; $k++) {
                    $fp += [Math]::Sqrt($k * 1.37) * [Math]::Sin($k * 0.017) + [Math]::Cos($k * 0.013)
                }
                if ([Math]::Abs($fp - $ExpFp) -gt 1e-6) { $ok = $false; break }

                $tag = [byte](($iter * 31) -band 0xFF)
                for ($off = 0; $off -lt $mem.Length; $off += 4096) { $mem[$off] = $tag }
                $iter++
            }
        } finally {
            $sha.Dispose()
            $mem = $null
        }
        return [PSCustomObject]@{ Ok = $ok; Iterations = $iter }
    }

    $pool = [RunspaceFactory]::CreateRunspacePool(1, $threads)
    $pool.Open()
    $handles = @()
    try {
        if (Get-Command -Name 'Set-BatteryTestKeepAwake' -ErrorAction SilentlyContinue) {
            Set-BatteryTestKeepAwake -Enable $true
        }
        for ($w = 0; $w -lt $threads; $w++) {
            $ps = [PowerShell]::Create()
            $ps.RunspacePool = $pool
            [void]$ps.AddScript($workerScript).AddArgument($ctrl).AddArgument($expectedHash).AddArgument($expectedFp)
            $handles += [PSCustomObject]@{ Ps = $ps; Async = $ps.BeginInvoke() }
        }

        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        while ($sw.Elapsed.TotalSeconds -lt $Seconds) {
            if ($ProgressState -and $ProgressState.CancelRequested) {
                $stopReason = 'Stopped Early by User'
                break
            }
            if ($ConsoleLive) {
                try {
                    if (-not [Console]::IsInputRedirected -and [Console]::KeyAvailable) {
                        $rk = [Console]::ReadKey($true)
                        if ($rk.Key -eq [ConsoleKey]::Q -or $rk.Key -eq [ConsoleKey]::Escape) {
                            $stopReason = 'Stopped Early by User'
                            break
                        }
                    }
                } catch {}
            }

            $el = $sw.Elapsed.TotalSeconds
            $samp = Get-ThermalSoakSample -ElapsedSec $el -NvidiaSmiPath $NvidiaSmiPath
            [void]$samples.Add($samp)
            if ($ProgressState) {
                $ProgressState.ElapsedSeconds = [int][Math]::Round($el)
                $ProgressState.RemainingSeconds = [Math]::Max(0, [int][Math]::Ceiling($Seconds - $el))
                $ProgressState.CurrentSample = $samp
                [void]$ProgressState.Samples.Add($samp)
            }

            if ($ConsoleLive) {
                $tStr = if ($null -ne $samp.CpuTempC) { "$($samp.CpuTempC)C" } else { 'N/A' }
                $cStr = if ($null -ne $samp.ClockPerfPct) { "$($samp.ClockPerfPct)%" } else { 'N/A' }
                $gStr = if ($null -ne $samp.GpuTempC) { (" | GPU: {0}C{1}" -f $samp.GpuTempC, $(if ($null -ne $samp.GpuPowerW) { " ($($samp.GpuPowerW)W)" } else { '' })) } else { '' }
                $elInt = [int][Math]::Floor($el)
                Write-Host ("`r  [SOAK {0:00}:{1:00}/{2:00}:{3:00}] Threads: {4} | CPU: {5} | Clk: {6}{7} | [Q]=Stop   " -f [Math]::Floor($elInt / 60), ($elInt % 60), [Math]::Floor($Seconds / 60), ($Seconds % 60), $threads, $tStr, $cStr, $gStr) -NoNewline -ForegroundColor Cyan
            }

            Start-Sleep -Milliseconds 1000
        }
        if ($ConsoleLive) { Write-Host '' }
    } finally {
        $ctrl.Stop = $true
        foreach ($h in $handles) {
            try {
                [void]$h.Async.AsyncWaitHandle.WaitOne(3000)
                $res = $h.Ps.EndInvoke($h.Async)
                foreach ($r in $res) {
                    if (-not $r.Ok) { $verificationPassed = $false }
                }
            } catch {} finally {
                try { $h.Ps.Dispose() } catch {}
            }
        }
        try { $pool.Close(); $pool.Dispose() } catch {}
        if (Get-Command -Name 'Set-BatteryTestKeepAwake' -ErrorAction SilentlyContinue) {
            Set-BatteryTestKeepAwake -Enable $false
        }
    }

    $summary = Measure-ThermalSoakSummary -Samples @($samples.ToArray()) -IdleTempC $idleTemp -VerificationPassed $verificationPassed -StopReason $stopReason
    if ($ProgressState) {
        $ProgressState.Running = $false
        $ProgressState.State = if ($stopReason -eq 'Completed') { 'Completed' } else { 'Stopped' }
        $ProgressState.Summary = $summary
    }
    return $summary
}
