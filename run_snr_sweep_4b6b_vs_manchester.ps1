param(
  [int]$MC_RUNS = 10,
  [int]$RUN_LMS_SECTION = 0,
  [int]$SIGMA_SCALE_X100 = 60,
  [ValidateSet("Both","AWGN Only","AWGN + Burst")]
  [string]$SCENARIO = "Both"
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$npDir = Join-Path $root "new_plan"
$manDir = Join-Path $root "FPGA"
$lmsDir = Join-Path $root "new_plan_lms"

$outCsv = Join-Path $root "snr_sweep_results_4b6b_vs_manchester.csv"
$outMd  = Join-Path $root "snr_sweep_report_4b6b_vs_manchester.md"

$snrLevels = @(0,2,4,6,8,10,12,14,16,18,20)
$scenarios = @(
  [pscustomobject]@{ Name = "AWGN Only";    UseBurst = 0; UseIsi = 0; Description = "sample-domain AWGN-like noise only" },
  [pscustomobject]@{ Name = "AWGN + Burst"; UseBurst = 1; UseIsi = 0; Description = "sample-domain AWGN-like noise plus burst interference, no ISI" }
)
if ($SCENARIO -ne "Both") {
  $scenarios = @($scenarios | Where-Object { $_.Name -eq $SCENARIO })
}

function Parse-AvgLine {
  param(
    [string]$Text,
    [string]$Tag
  )
  $regex = "\[$Tag\]\[AVG\] SNR_DB=(\d+) BERc_ppm=(\d+) BERe_ppm=(\d+) FSR=([0-9]+\.[0-9]+)"
  $m = [regex]::Match($Text, $regex)
  if (-not $m.Success) { throw "Cannot parse avg line for tag '$Tag'." }
  return @{
    SNR_DB   = [int]$m.Groups[1].Value
    BERc_ppm = [int]$m.Groups[2].Value
    BERe_ppm = [int]$m.Groups[3].Value
    FSR      = [double]$m.Groups[4].Value
  }
}

function Build-Run-4B6B {
  param([int]$MC,[int]$SNR,[int]$SigmaScale,[int]$UseBurst,[int]$UseIsi)
  Push-Location $npDir
  try {
    $cmd = "iverilog -g2005-sv -P tb_np_system_loopback_snr_mc.MC_RUNS=$MC -P tb_np_system_loopback_snr_mc.SNR_DB=$SNR -P tb_np_system_loopback_snr_mc.SIGMA_SCALE_X100=$SigmaScale -P tb_np_system_loopback_snr_mc.USE_BURST=$UseBurst -P tb_np_system_loopback_snr_mc.USE_ISI=$UseIsi -o sim_np_snr_mc np_cmd_gen.v np_frame_builder_tx.v np_4b6b_enc.v np_6b4b_dec.v np_frame_parser_rx.v np_tx_ook_phy.v np_rx_frontend_sync.v np_oversample_vote.v np_vlc_tx_top.v np_vlc_tx_top_cont.v np_vlc_rx_top.v np_vlc_rx_top_osr.v tb_np_system_loopback_snr_mc.v"
    Invoke-Expression $cmd | Out-Null
    $out = (& vvp .\sim_np_snr_mc) | Out-String
    return Parse-AvgLine -Text $out -Tag "NP_SNR_MC"
  } finally { Pop-Location }
}

function Build-Run-MAN {
  param([int]$MC,[int]$SNR,[int]$SigmaScale,[int]$UseBurst,[int]$UseIsi)
  Push-Location $manDir
  try {
    $cmd = "iverilog -g2005-sv -P tb_vlc_loopback_snr_mc.MC_RUNS=$MC -P tb_vlc_loopback_snr_mc.SNR_DB=$SNR -P tb_vlc_loopback_snr_mc.SIGMA_SCALE_X100=$SigmaScale -P tb_vlc_loopback_snr_mc.USE_BURST=$UseBurst -P tb_vlc_loopback_snr_mc.USE_ISI=$UseIsi -o sim_fpga_snr_mc cmd_gen.v crc8_core.v ctrl_exec.v frame_builder_tx.v frame_parser_rx.v manchester_enc.v manchester_dec.v oversample_vote.v rx_frontend_sync.v tx_phy_out.v vlc_tx_top.v vlc_rx_top.v vlc_system_top.v tb_vlc_loopback_snr_mc.v"
    Invoke-Expression $cmd | Out-Null
    $out = (& vvp .\sim_fpga_snr_mc) | Out-String
    return Parse-AvgLine -Text $out -Tag "MAN_SNR_MC"
  } finally { Pop-Location }
}

function Parse-LmsAvgLine {
  param([string]$Text)
  $m = [regex]::Match($Text, "\[NP_LMS_MC\]\[AVG\] EQ=(\d+) BERc_ppm=(\d+) BERe_ppm=(\d+) FSR=([0-9]+\.[0-9]+)")
  if (-not $m.Success) { throw "Cannot parse LMS avg line." }
  return @{
    EQ       = [int]$m.Groups[1].Value
    BERc_ppm = [int]$m.Groups[2].Value
    BERe_ppm = [int]$m.Groups[3].Value
    FSR      = [double]$m.Groups[4].Value
  }
}

function Build-Run-LMS {
  param(
    [int]$MC,
    [int]$SNR,
    [int]$EqEnable,
    [int]$EqAdaptEnable
  )
  Push-Location $lmsDir
  try {
    $cmd = "iverilog -g2005-sv -P tb_np_system_loopback_mc.MC_RUNS=$MC -P tb_np_system_loopback_mc.SNR_DB=$SNR -P tb_np_system_loopback_mc.USE_AWGN=1 -P tb_np_system_loopback_mc.FLIP_PPM=0 -P tb_np_system_loopback_mc.BURST_PPM=0 -P tb_np_system_loopback_mc.BURST_LEN=4 -P tb_np_system_loopback_mc.ISI_A0=64 -P tb_np_system_loopback_mc.ISI_A1=28 -P tb_np_system_loopback_mc.ISI_A2=12 -P tb_np_system_loopback_mc.EQ_ENABLE=$EqEnable -P tb_np_system_loopback_mc.EQ_ADAPT_ENABLE=$EqAdaptEnable -P tb_np_system_loopback_mc.EQ_W0_INIT=64 -P tb_np_system_loopback_mc.EQ_W1_INIT=-28 -P tb_np_system_loopback_mc.EQ_W2_INIT=12 -P tb_np_system_loopback_mc.EQ_ADAPT_DECIM=32 -o sim_lms_snr_mc np_cmd_gen.v np_frame_builder_tx.v np_4b6b_enc.v np_6b4b_dec.v np_frame_parser_rx.v np_tx_ook_phy.v np_rx_frontend_sync.v np_oversample_vote.v np_oversample_metric.v np_eq_lms3.v np_vlc_tx_top.v np_vlc_tx_top_cont.v np_vlc_rx_top.v np_vlc_rx_top_osr.v tb_np_system_loopback_mc.v"
    Invoke-Expression $cmd | Out-Null
    $out = (& vvp .\sim_lms_snr_mc) | Out-String
    return Parse-LmsAvgLine -Text $out
  } finally { Pop-Location }
}

$rows = @()
$rowsLms = @()
Write-Host "=== Verilog SNR Sweep: 4B6B vs Manchester ==="
Write-Host "MC_RUNS = $MC_RUNS"
Write-Host "SIGMA_SCALE_X100 = $SIGMA_SCALE_X100"

foreach ($sc in $scenarios) {
  Write-Host ""
  Write-Host ("=== Scenario: {0} ===" -f $sc.Name)
  foreach ($snr in $snrLevels) {
    Write-Host ""
    Write-Host ("--- SNR Point: {0} dB ---" -f $snr)
    $r4 = Build-Run-4B6B -MC $MC_RUNS -SNR $snr -SigmaScale $SIGMA_SCALE_X100 -UseBurst $sc.UseBurst -UseIsi $sc.UseIsi
    $rm = Build-Run-MAN  -MC $MC_RUNS -SNR $snr -SigmaScale $SIGMA_SCALE_X100 -UseBurst $sc.UseBurst -UseIsi $sc.UseIsi
    Write-Host ("4B6B -> FSR={0:N3}, BERe={1} ppm" -f $r4.FSR, $r4.BERe_ppm)
    Write-Host ("MAN  -> FSR={0:N3}, BERe={1} ppm" -f $rm.FSR, $rm.BERe_ppm)

    $rows += [pscustomobject]@{
      Scenario                       = $sc.Name
      USE_BURST                      = $sc.UseBurst
      USE_ISI                        = $sc.UseIsi
      SNR_DB                         = $snr
      FourB6B_BERc_ppm               = $r4.BERc_ppm
      FourB6B_BERe_ppm               = $r4.BERe_ppm
      FourB6B_FSR                    = [math]::Round($r4.FSR, 3)
      Manchester_BERc_ppm            = $rm.BERc_ppm
      Manchester_BERe_ppm            = $rm.BERe_ppm
      Manchester_FSR                 = [math]::Round($rm.FSR, 3)
      Delta_BERe_ppm_MAN_minus_4B6B  = $rm.BERe_ppm - $r4.BERe_ppm
      Delta_FSR_4B6B_minus_MAN       = [math]::Round($r4.FSR - $rm.FSR, 3)
    }

    if (($RUN_LMS_SECTION -ne 0) -and ($sc.Name -eq "AWGN Only")) {
      $rlOn  = Build-Run-LMS -MC $MC_RUNS -SNR $snr -EqEnable 1 -EqAdaptEnable 1
      $rlOff = Build-Run-LMS -MC $MC_RUNS -SNR $snr -EqEnable 0 -EqAdaptEnable 0
      Write-Host ("LMS ON  -> FSR={0:N3}, BERe={1} ppm" -f $rlOn.FSR, $rlOn.BERe_ppm)
      Write-Host ("LMS OFF -> FSR={0:N3}, BERe={1} ppm" -f $rlOff.FSR, $rlOff.BERe_ppm)

      $rowsLms += [pscustomobject]@{
        SNR_DB                         = $snr
        LMS_ON_BERc_ppm                = $rlOn.BERc_ppm
        LMS_ON_BERe_ppm                = $rlOn.BERe_ppm
        LMS_ON_FSR                     = [math]::Round($rlOn.FSR, 3)
        LMS_OFF_BERc_ppm               = $rlOff.BERc_ppm
        LMS_OFF_BERe_ppm               = $rlOff.BERe_ppm
        LMS_OFF_FSR                    = [math]::Round($rlOff.FSR, 3)
        Delta_FSR_ON_minus_OFF         = [math]::Round($rlOn.FSR - $rlOff.FSR, 3)
        Delta_BERe_ppm_OFF_minus_ON    = $rlOff.BERe_ppm - $rlOn.BERe_ppm
      }
    }
  }
}

$rows | Export-Csv -Path $outCsv -NoTypeInformation -Encoding UTF8

$md = @()
$md += "# Verilog SNR扫描实验记录：4B6B 与 Manchester 对比"
$md += ""
$md += "- 实验时间：$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
$md += "- 每个SNR点的Monte Carlo轮数：$MC_RUNS"
$md += "- 噪声强度缩放系数：$SIGMA_SCALE_X100 / 100"
$md += "- 每轮发送帧数：200帧，每帧payload为1 byte"
$md += "- 信道模型：与MATLAB脚本保持对应，分为 `AWGN Only` 和 `AWGN + Burst` 两种场景；两者均采用采样域AWGN风格噪声，并按Eb/N0风格进行噪声强度折算"
$md += "- 突发干扰参数：启用时 `USE_BURST=1`，`BURST_START_PPM=8`，突发长度为8到40个采样点，`BURST_SIGMA=96`"
$md += ""
$md += "## MATLAB与Verilog场景对应关系"
$md += ""
$md += "| 场景 | MATLAB信道开关 | Verilog TB参数 |"
$md += "|---|---|---|"
$md += "| AWGN Only | enable_awgn=1，enable_burst=0，enable_isi=0 | USE_BURST=0，USE_ISI=0 |"
$md += "| AWGN + Burst | enable_awgn=1，enable_burst=1，enable_isi=0 | USE_BURST=1，USE_ISI=0 |"

foreach ($sc in $scenarios) {
  $md += ""
  $md += "## 结果表：$($sc.Name)"
  $md += ""
  $md += "| SNR(dB) | 4B6B帧恢复率FSR | 4B6B有效误码率BERe(ppm) | Manchester帧恢复率FSR | Manchester有效误码率BERe(ppm) | FSR差值(4B6B-MAN) | BERe差值(MAN-4B6B) |"
  $md += "|---:|---:|---:|---:|---:|---:|---:|"
  foreach ($r in ($rows | Where-Object { $_.Scenario -eq $sc.Name })) {
    $md += "| $($r.SNR_DB) | $($r.FourB6B_FSR) | $($r.FourB6B_BERe_ppm) | $($r.Manchester_FSR) | $($r.Manchester_BERe_ppm) | $($r.Delta_FSR_4B6B_minus_MAN) | $($r.Delta_BERe_ppm_MAN_minus_4B6B) |"
  }
}

if ($RUN_LMS_SECTION -ne 0) {
  $md += ""
  $md += "## LMS开关随SNR变化对比（new_plan_lms，固定ISI=64/28/12，无随机翻转和突发干扰）"
  $md += ""
  $md += "| SNR(dB) | LMS开启FSR | LMS开启BERe(ppm) | LMS关闭FSR | LMS关闭BERe(ppm) | FSR差值(ON-OFF) | BERe差值(OFF-ON) |"
  $md += "|---:|---:|---:|---:|---:|---:|---:|"
  foreach ($r in $rowsLms) {
    $md += "| $($r.SNR_DB) | $($r.LMS_ON_FSR) | $($r.LMS_ON_BERe_ppm) | $($r.LMS_OFF_FSR) | $($r.LMS_OFF_BERe_ppm) | $($r.Delta_FSR_ON_minus_OFF) | $($r.Delta_BERe_ppm_OFF_minus_ON) |"
  }
}

$md | Set-Content -Path $outMd -Encoding UTF8

Write-Host ""
Write-Host "=== Sweep Finished ==="
Write-Host "CSV: $outCsv"
Write-Host "MD : $outMd"
