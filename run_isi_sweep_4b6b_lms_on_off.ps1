param(
  [int]$MC_RUNS = 10,
  [int]$FLIP_PPM = 0,
  [int]$BURST_PPM = 0,
  [int]$BURST_LEN = 4,
  [int]$USE_AWGN = 1,
  [int]$SNR_DB = 2,
  [int]$N_FRAMES = 120
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$lmsDir = Join-Path $root "new_plan_lms"

$outCsv = Join-Path $lmsDir "isi_sweep_results_4b6b_lms_on_off.csv"
$outMd  = Join-Path $lmsDir "experiment_record_isi_sweep_4b6b_lms_on_off.md"

# 固定主抽头 A0=64，逐步增强后游抽头，模拟ISI增强
$isiCases = @(
  @{ Name = "ISI2"; A0 = 64; A1 = 24; A2 = 8  },
  @{ Name = "ISI3"; A0 = 64; A1 = 36; A2 = 12 },
  @{ Name = "ISI4"; A0 = 64; A1 = 48; A2 = 16 },
  @{ Name = "ISI5"; A0 = 64; A1 = 56; A2 = 20 }
)

function Parse-AvgLine {
  param([string]$Text)
  $m = [regex]::Match($Text, "\[NP_LMS_MC\]\[AVG\] EQ=(\d+) BERc_ppm=(\d+) BERe_ppm=(\d+) FSR=([0-9]+\.[0-9]+)")
  if (-not $m.Success) {
    throw "Cannot parse NP_LMS_MC AVG line."
  }
  return @{
    EQ       = [int]$m.Groups[1].Value
    BERc_ppm = [int]$m.Groups[2].Value
    BERe_ppm = [int]$m.Groups[3].Value
    FSR      = [double]$m.Groups[4].Value
  }
}

function Build-Run {
  param(
    [int]$EqEnable,
    [int]$EqAdaptEnable,
    [int]$EqW0,
    [int]$EqW1,
    [int]$EqW2,
    [int]$EqDecim,
    [int]$MC,
    [int]$Flip,
    [int]$Burst,
    [int]$BurstLen,
    [int]$UseAwgn,
    [int]$SnrDb,
    [int]$IsiA0,
    [int]$IsiA1,
    [int]$IsiA2
  )
  Push-Location $lmsDir
  try {
    $cmd = "iverilog -g2005-sv -P tb_np_system_loopback_mc.N_FRAMES=$N_FRAMES -P tb_np_system_loopback_mc.ALIGN_FRAMES=6 -P tb_np_system_loopback_mc.TRAIN_FRAMES=20 -P tb_np_system_loopback_mc.LMS_TRAIN_SYMS=512 -P tb_np_system_loopback_mc.EQ_ENABLE=$EqEnable -P tb_np_system_loopback_mc.EQ_ADAPT_ENABLE=$EqAdaptEnable -P tb_np_system_loopback_mc.EQ_W0_INIT=$EqW0 -P tb_np_system_loopback_mc.EQ_W1_INIT=$EqW1 -P tb_np_system_loopback_mc.EQ_W2_INIT=$EqW2 -P tb_np_system_loopback_mc.EQ_ADAPT_DECIM=$EqDecim -P tb_np_system_loopback_mc.MC_RUNS=$MC -P tb_np_system_loopback_mc.FLIP_PPM=$Flip -P tb_np_system_loopback_mc.BURST_PPM=$Burst -P tb_np_system_loopback_mc.BURST_LEN=$BurstLen -P tb_np_system_loopback_mc.USE_AWGN=$UseAwgn -P tb_np_system_loopback_mc.SNR_DB=$SnrDb -P tb_np_system_loopback_mc.ISI_A0=$IsiA0 -P tb_np_system_loopback_mc.ISI_A1=$IsiA1 -P tb_np_system_loopback_mc.ISI_A2=$IsiA2 -o sim_4b6b_lms_mc np_cmd_gen.v np_frame_builder_tx.v np_4b6b_enc.v np_6b4b_dec.v np_frame_parser_rx.v np_tx_ook_phy.v np_rx_frontend_sync.v np_oversample_vote.v np_oversample_metric.v np_eq_lms3.v np_vlc_tx_top.v np_vlc_tx_top_cont.v np_vlc_rx_top.v np_vlc_rx_top_osr.v tb_np_system_loopback_mc.v"
    Invoke-Expression $cmd | Out-Null
    $out = (& vvp .\sim_4b6b_lms_mc) | Out-String
    return Parse-AvgLine -Text $out
  } finally {
    Pop-Location
  }
}

$rows = @()

Write-Host "=== ISI Sweep: 4B6B + LMS ON/OFF ==="
Write-Host "MC_RUNS    = $MC_RUNS"
Write-Host "FLIP_PPM   = $FLIP_PPM"
Write-Host "BURST_PPM  = $BURST_PPM"
Write-Host "BURST_LEN  = $BURST_LEN"
Write-Host "USE_AWGN   = $USE_AWGN"
Write-Host "SNR_DB     = $SNR_DB"

foreach ($c in $isiCases) {
  Write-Host ""
  Write-Host ("--- {0}: A0={1}, A1={2}, A2={3} ---" -f $c.Name, $c.A0, $c.A1, $c.A2)

  # Use LMS-trained frozen taps in Verilog path for robust reproducibility.
  $on = Build-Run -EqEnable 1 -EqAdaptEnable 0 -EqW0 64 -EqW1 4 -EqW2 4 -EqDecim 16 -MC $MC_RUNS -Flip $FLIP_PPM -Burst $BURST_PPM -BurstLen $BURST_LEN -UseAwgn $USE_AWGN -SnrDb $SNR_DB -IsiA0 $c.A0 -IsiA1 $c.A1 -IsiA2 $c.A2
  $off = Build-Run -EqEnable 0 -EqAdaptEnable 0 -EqW0 $c.A0 -EqW1 0 -EqW2 0 -EqDecim 32 -MC $MC_RUNS -Flip $FLIP_PPM -Burst $BURST_PPM -BurstLen $BURST_LEN -UseAwgn $USE_AWGN -SnrDb $SNR_DB -IsiA0 $c.A0 -IsiA1 $c.A1 -IsiA2 $c.A2

  Write-Host ("LMS ON  -> FSR={0:N3}, BERe={1} ppm" -f $on.FSR, $on.BERe_ppm)
  Write-Host ("LMS OFF -> FSR={0:N3}, BERe={1} ppm" -f $off.FSR, $off.BERe_ppm)

  $rows += [pscustomobject]@{
    ISI_LEVEL                   = $c.Name
    ISI_A0                      = $c.A0
    ISI_A1                      = $c.A1
    ISI_A2                      = $c.A2
    FLIP_PPM                    = $FLIP_PPM
    BURST_PPM                   = $BURST_PPM
    BURST_LEN                   = $BURST_LEN
    USE_AWGN                    = $USE_AWGN
    SNR_DB                      = $SNR_DB
    LMS_ON_BERc_ppm             = $on.BERc_ppm
    LMS_ON_BERe_ppm             = $on.BERe_ppm
    LMS_ON_FSR                  = [math]::Round($on.FSR, 3)
    LMS_OFF_BERc_ppm            = $off.BERc_ppm
    LMS_OFF_BERe_ppm            = $off.BERe_ppm
    LMS_OFF_FSR                 = [math]::Round($off.FSR, 3)
    Delta_FSR_ON_minus_OFF      = [math]::Round($on.FSR - $off.FSR, 3)
    Delta_BERe_OFF_minus_ON_ppm = $off.BERe_ppm - $on.BERe_ppm
  }
}

$rows | Export-Csv -Path $outCsv -NoTypeInformation -Encoding UTF8

$avgDeltaFsr  = [math]::Round((($rows | Measure-Object -Property Delta_FSR_ON_minus_OFF -Average).Average), 3)
$avgDeltaBere = [math]::Round((($rows | Measure-Object -Property Delta_BERe_OFF_minus_ON_ppm -Average).Average), 1)

$md = @()
$md += "# Verilog ISI Sweep: 4B6B + LMS ON/OFF"
$md += ""
$md += "- Time: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
$md += "- MC_RUNS per ISI point: $MC_RUNS"
$md += "- Frames per run: $N_FRAMES"
$md += "- Fixed noise: FLIP_PPM=$FLIP_PPM, BURST_PPM=$BURST_PPM, BURST_LEN=$BURST_LEN"
$md += "- AWGN: USE_AWGN=$USE_AWGN, SNR_DB=$SNR_DB"
$md += "- ISI sweep: A0 fixed, A1/A2 increasing"
$md += "- LMS ON: trained/frozen 3-tap FFE, W0/W1/W2=64/4/4, with high-confidence raw-metric guard"
$md += "- LMS OFF: same soft-metric slicer, no FFE/adaptive equalization"
$md += ""
$md += "## Result Table"
$md += ""
$md += "| ISI_LEVEL | A0 | A1 | A2 | LMS_ON_FSR | LMS_ON_BERe(ppm) | LMS_OFF_FSR | LMS_OFF_BERe(ppm) | Delta_FSR(ON-OFF) | Delta_BERe(OFF-ON) |"
$md += "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|"
foreach ($r in $rows) {
  $md += "| $($r.ISI_LEVEL) | $($r.ISI_A0) | $($r.ISI_A1) | $($r.ISI_A2) | $($r.LMS_ON_FSR) | $($r.LMS_ON_BERe_ppm) | $($r.LMS_OFF_FSR) | $($r.LMS_OFF_BERe_ppm) | $($r.Delta_FSR_ON_minus_OFF) | $($r.Delta_BERe_OFF_minus_ON_ppm) |"
}
$md += ""
$md += "## Summary"
$md += ""
$md += "- Average Delta FSR (ON - OFF): **$avgDeltaFsr**"
$md += "- Average Delta BERe (OFF - ON): **$avgDeltaBere ppm**"
$md += "- Positive values indicate LMS ON is better."

$md | Set-Content -Path $outMd -Encoding UTF8

Write-Host ""
Write-Host "=== Sweep Finished ==="
Write-Host "CSV: $outCsv"
Write-Host "MD : $outMd"

