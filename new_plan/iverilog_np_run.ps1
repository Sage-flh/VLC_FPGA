$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot

$src = @(
  "np_cmd_gen.v",
  "np_frame_builder_tx.v",
  "np_4b6b_enc.v",
  "np_6b4b_dec.v",
  "np_frame_parser_rx.v",
  "np_tx_ook_phy.v",
  "np_rx_frontend_sync.v",
  "np_oversample_vote.v",
  "np_vlc_tx_top.v",
  "np_vlc_tx_top_cont.v",
  "np_vlc_rx_top.v",
  "np_vlc_rx_top_osr.v"
)

Write-Host "=== Build/Run tb_np_tx_top ==="
iverilog -g2005-sv -o sim_np_tx @src tb_np_tx_top.v
vvp .\sim_np_tx

Write-Host "=== Build/Run tb_np_rx_top ==="
iverilog -g2005-sv -o sim_np_rx @src tb_np_rx_top.v
vvp .\sim_np_rx

Write-Host "=== Build/Run tb_np_loopback ==="
iverilog -g2005-sv -o sim_np_loopback @src tb_np_loopback.v
vvp .\sim_np_loopback

Write-Host "=== Build/Run tb_np_loopback (noisy case) ==="
iverilog -g2005-sv -P tb_np_loopback.FLIP_PPM=8 -P tb_np_loopback.BURST_PPM=4 -P tb_np_loopback.BURST_LEN=4 -o sim_np_loopback_noisy @src tb_np_loopback.v
vvp .\sim_np_loopback_noisy

Write-Host "=== Build/Run tb_np_system_loopback (clean) ==="
iverilog -g2005-sv -o sim_np_system_clean @src tb_np_system_loopback.v
vvp .\sim_np_system_clean

Write-Host "=== Build/Run tb_np_system_loopback (noisy) ==="
iverilog -g2005-sv -P tb_np_system_loopback.FLIP_PPM=6 -P tb_np_system_loopback.BURST_PPM=3 -P tb_np_system_loopback.BURST_LEN=4 -o sim_np_system_noisy @src tb_np_system_loopback.v
vvp .\sim_np_system_noisy

Write-Host "=== Build/Run tb_np_system_loopback_mc (10x200, noisy) ==="
iverilog -g2005-sv -P tb_np_system_loopback_mc.FLIP_PPM=6 -P tb_np_system_loopback_mc.BURST_PPM=3 -P tb_np_system_loopback_mc.BURST_LEN=4 -o sim_np_system_mc @src tb_np_system_loopback_mc.v
vvp .\sim_np_system_mc
