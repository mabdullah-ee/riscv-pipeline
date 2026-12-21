<#
.SYNOPSIS
    Full QuestaSim regression suite for the 5-Stage Pipelined RISC-V (RV32I) Processor.
.DESCRIPTION
    1. Compiles (vlog -sv -lint) and runs all 9 unit testbenches in tb/.
    2. Compiles (vlog -sv -lint) and runs all tests/t*.hex across BP_MODE 0, 1, and 2.
    3. Enforces zero compile/simulation errors & warnings, expected DMEM/register checks,
       exact stall-count assertions, and cross-mode DMEM + register file parity.
    4. Prints a formatted regression & performance summary table.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools/run_all_questa.ps1
    powershell -ExecutionPolicy Bypass -File tools/run_all_questa.ps1 -Waveforms
#>
param(
    [switch]$Waveforms
)

$ErrorActionPreference = "Continue"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot  = Split-Path -Parent $ScriptDir
Push-Location $RepoRoot

if (-not (Get-Command vlog -ErrorAction SilentlyContinue) -or -not (Get-Command vsim -ErrorAction SilentlyContinue)) {
    Write-Error "ERROR: QuestaSim 'vlog' and 'vsim' must be on PATH."
    Pop-Location
    exit 1
}

$TmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("riscv_questa_" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $TmpDir | Out-Null

$Passes   = 0
$Failures = 0
$Records  = New-Object System.Collections.ArrayList

try {
    Write-Output "============================================================"
    Write-Output "  1. Unit Testbenches (QuestaSim vlog -sv -lint + vsim -c)"
    Write-Output "============================================================"

    $UnitMods = @("alu", "branch_cmp", "dmem", "ex_mem", "mem_wb", "forwarding_unit", "hazard_unit", "branch_predictor")
    foreach ($mod in $UnitMods) {
        $clog = & vlog -sv -lint -quiet "rtl/$mod.sv" "tb/tb_$mod.sv" 2>&1
        $cerr = $LASTEXITCODE
        $cwarn = ($clog | Select-String "Warning:|Error:").Count
        if ($cerr -ne 0 -or $cwarn -gt 0) {
            Write-Output "FAIL [compile/lint]: tb_$mod"
            $clog | ForEach-Object { Write-Output $_ }
            $Failures++
            continue
        }
        $slog = & vsim -c -quiet -do "run -all; quit -f" "tb_$mod" 2>&1
        $passLine = ($slog | Select-String "PASS:").Line
        $failLine = ($slog | Select-String "FAIL:").Line
        $ewLine   = ($slog | Select-String "Errors: 0, Warnings: 0")
        if ($passLine -and (-not $failLine) -and $ewLine) {
            Write-Output ("PASS: tb_{0,-17} -> {1}" -f $mod, ($passLine -replace '^#\s*', ''))
            $Passes++
        } else {
            Write-Output "FAIL [sim]: tb_$mod"
            $slog | ForEach-Object { Write-Output $_ }
            $Failures++
        }
    }

    # Front-end integration unit testbench
    $feFiles = @(
        "rtl/pc_logic.sv", "rtl/imem.sv", "rtl/if_id.sv", "rtl/immgen.sv",
        "rtl/control.sv", "rtl/regfile.sv", "rtl/id_ex.sv", "tb/tb_frontend.sv"
    )
    $clog = & vlog -sv -lint -quiet @feFiles 2>&1
    $cerr = $LASTEXITCODE
    $cwarn = ($clog | Select-String "Warning:|Error:").Count
    if ($cerr -ne 0 -or $cwarn -gt 0) {
        Write-Output "FAIL [compile/lint]: tb_frontend"
        $clog | ForEach-Object { Write-Output $_ }
        $Failures++
    } else {
        $slog = & vsim -c -quiet -do "run -all; quit -f" tb_frontend 2>&1
        $passLine = ($slog | Select-String "PASS:").Line
        $failLine = ($slog | Select-String "FAIL:").Line
        $ewLine   = ($slog | Select-String "Errors: 0, Warnings: 0")
        if ($passLine -and (-not $failLine) -and $ewLine) {
            Write-Output ("PASS: tb_{0,-17} -> {1}" -f "frontend", ($passLine -replace '^#\s*', ''))
            $Passes++
        } else {
            Write-Output "FAIL [sim]: tb_frontend"
            $slog | ForEach-Object { Write-Output $_ }
            $Failures++
        }
    }

    Write-Output ""
    Write-Output "============================================================"
    Write-Output "  2. Full Pipeline Regression Matrix (T1-T10 x BP_MODE 0/1/2)"
    Write-Output "============================================================"

    $HexFiles = Get-ChildItem -Path "tests" -Filter "t*.hex" | Sort-Object Name
    if ($HexFiles.Count -eq 0) {
        throw "No test hex files found under tests/t*.hex"
    }

    if ($Waveforms -and (-not (Test-Path "docs/waveforms"))) {
        New-Item -ItemType Directory -Path "docs/waveforms" | Out-Null
    }

    $RtlFiles = @(Get-ChildItem -Path "rtl" -Filter "*.sv" | Sort-Object Name | ForEach-Object { "rtl/$($_.Name)" })

    foreach ($hf in $HexFiles) {
        $base    = $hf.BaseName
        $hexRel  = "tests/$($hf.Name)"
        $expRel  = "tests/expected/$base.txt"
        $m0Dump  = Join-Path $TmpDir "${base}_m0.state"
        $m1Dump  = Join-Path $TmpDir "${base}_m1.state"
        $m2Dump  = Join-Path $TmpDir "${base}_m2.state"
        $m0Cycles = 0

        foreach ($mode in @(0, 1, 2)) {
            $dumpFile = Join-Path $TmpDir "${base}_m${mode}.state"
            $vlogArgs = @(
                "-sv", "-lint", "-quiet",
                "+define+BP_MODE=2'd$mode",
                ('+define+HEX_FILE=\"' + $hexRel + '\"')
            ) + $RtlFiles + @("tb/tb_top.sv")

            $clog = & vlog @vlogArgs 2>&1
            $cerr = $LASTEXITCODE
            $cwarn = ($clog | Select-String "Warning:|Error:").Count
            if ($cerr -ne 0 -or $cwarn -gt 0) {
                Write-Output "FAIL [compile/lint]: $base (BP_MODE=$mode)"
                $clog | ForEach-Object { Write-Output $_ }
                $Failures++
                continue
            }

            $vsimArgs = @("-c", "-quiet")
            $plusArgs = @("+DUMP_MEM=$dumpFile")
            if (Test-Path $expRel) {
                $plusArgs += "+EXP=$expRel"
            }
            if ($base -like "t03*" -or $base -like "t04*" -or $base -like "t09*") {
                $plusArgs += "+EXPECT_STALLS=0"
            }
            if ($base -like "t05*") {
                $plusArgs += "+EXPECT_STALLS=8"
            }
            if ($Waveforms) {
                $vsimArgs += "-voptargs=+acc"
                $plusArgs += "+VCD=docs/waveforms/${base}_mode${mode}.vcd"
            } else {
                $plusArgs += "+NODUMP"
            }

            $slog = & vsim @vsimArgs -do "run -all; quit -f" tb_top @plusArgs 2>&1
            $modeMatch = $slog | Select-String -Pattern '^\s*#?\s*MODE=' | Select-Object -First 1
            $modeLine  = if ($modeMatch) { [string]$modeMatch.Line } else { "" }
            $passMatch = $slog | Select-String -Pattern '^\s*#?\s*PASS:' | Select-Object -First 1
            $passLine  = if ($passMatch) { [string]$passMatch.Line } else { "" }
            $failMatch = $slog | Select-String -Pattern '^\s*#?\s*FAIL:' | Select-Object -First 1
            $failLine  = if ($failMatch) { [string]$failMatch.Line } else { "" }
            $errLine   = ($slog | Select-String "Errors: 0")
            $warnOk    = if ($Waveforms) { $true } else { [bool]($slog | Select-String "Errors: 0, Warnings: 0") }

            $status = "FAIL"
            if ($passLine -and (-not $failLine) -and $errLine -and $warnOk -and $modeLine) {
                $status = "PASS"
                $Passes++
            } else {
                $Failures++
                Write-Output "FAIL [sim]: $base (BP_MODE=$mode)"
                $slog | ForEach-Object { Write-Output $_ }
            }

            if ($modeLine -match 'MODE=(\d+)\s+CYCLES=(\d+)\s+INSTR=(\d+)\s+CPI=([0-9.]+)\s+BR=(\d+)\s+MISP=(\d+)\s+STALL=(\d+)') {
                $cyc = [int]$Matches[2]
                if ($mode -eq 0) { $m0Cycles = $cyc }
                $spd = if ($m0Cycles -gt 0 -and $cyc -gt 0) { "{0:F3}x" -f ($m0Cycles / $cyc) } else { "N/A" }
                [void]$Records.Add([PSCustomObject]@{
                    Test    = $base
                    Mode    = $mode
                    Status  = $status
                    Cycles  = $cyc
                    Instr   = [int]$Matches[3]
                    CPI     = $Matches[4]
                    BR      = [int]$Matches[5]
                    MISP    = [int]$Matches[6]
                    STALL   = [int]$Matches[7]
                    Speedup = $spd
                })
            }
        }

        # Cross-mode DMEM + Register File exact parity check
        if ((Test-Path $m0Dump) -and (Test-Path $m1Dump) -and (Test-Path $m2Dump)) {
            $h0 = (Get-FileHash $m0Dump -Algorithm SHA256).Hash
            $h1 = (Get-FileHash $m1Dump -Algorithm SHA256).Hash
            $h2 = (Get-FileHash $m2Dump -Algorithm SHA256).Hash
            if ($h0 -eq $h1 -and $h0 -eq $h2) {
                Write-Output "PASS [parity]: $base DMEM + RegFile identical across BP_MODE 0, 1, 2"
                $Passes++
            } else {
                Write-Output "FAIL [parity]: $base state mismatch across BP_MODE 0, 1, 2!"
                $Failures++
            }
        }
    }

    Write-Output ""
    Write-Output "============================================================"
    Write-Output "  3. Regression & Performance Summary"
    Write-Output "============================================================"
    Write-Output "| Test          | Mode | Status | Cycles | Instr | CPI   | BR  | MISP | STALL | Speedup |"
    Write-Output "| ------------- | ---- | ------ | ------ | ----- | ----- | --- | ---- | ----- | ------- |"
    foreach ($r in $Records) {
        Write-Output ("| {0,-13} | {1,-4} | {2,-6} | {3,6} | {4,5} | {5,5} | {6,3} | {7,4} | {8,5} | {9,7} |" -f `
            $r.Test, $r.Mode, $r.Status, $r.Cycles, $r.Instr, $r.CPI, $r.BR, $r.MISP, $r.STALL, $r.Speedup)
    }

    Write-Output ""
    Write-Output "============================================================"
    Write-Output "  Regression Complete: $Passes passed, $Failures failed"
    Write-Output "============================================================"
}
finally {
    if (Test-Path $TmpDir) {
        Remove-Item -Recurse -Force $TmpDir -ErrorAction SilentlyContinue
    }
    Remove-Item -Force -ErrorAction SilentlyContinue "tb_fe_prog.hex"
    Pop-Location
}

if ($Failures -ne 0) { exit 1 }
exit 0
