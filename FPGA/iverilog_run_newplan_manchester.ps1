$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot

$src = @(
  "cmd_gen.v",
  "crc8_core.v",
  "ctrl_exec.v",
  "frame_builder_tx.v",
  "frame_parser_rx.v",
  "manchester_enc.v",
  "manchester_dec.v",
  "oversample_vote.v",
  "rx_frontend_sync.v",
  "tx_phy_out.v",
  "vlc_tx_top.v",
  "vlc_rx_top.v",
  "vlc_system_top.v"
)

Write-Host "=== Build/Run tb_vlc_tx_top ==="
iverilog -g2005-sv -o sim_fpga_tx @src tb_vlc_tx_top.v
vvp .\sim_fpga_tx

Write-Host "=== Build/Run tb_vlc_rx_top ==="
iverilog -g2005-sv -o sim_fpga_rx @src tb_vlc_rx_top.v
vvp .\sim_fpga_rx

Write-Host "=== Build/Run tb_vlc_loopback (clean) ==="
iverilog -g2005-sv -o sim_fpga_loop_clean @src tb_vlc_loopback.v
vvp .\sim_fpga_loop_clean

Write-Host "=== Build/Run tb_vlc_loopback (noisy) ==="
iverilog -g2005-sv -P tb_vlc_loopback.FLIP_PPM=6 -P tb_vlc_loopback.BURST_PPM=3 -P tb_vlc_loopback.BURST_LEN=4 -o sim_fpga_loop_noisy @src tb_vlc_loopback.v
vvp .\sim_fpga_loop_noisy

Write-Host "=== Build/Run tb_vlc_loopback_mc (10x200, noisy) ==="
iverilog -g2005-sv -P tb_vlc_loopback_mc.FLIP_PPM=6 -P tb_vlc_loopback_mc.BURST_PPM=3 -P tb_vlc_loopback_mc.BURST_LEN=4 -o sim_fpga_loop_mc @src tb_vlc_loopback_mc.v
vvp .\sim_fpga_loop_mc
