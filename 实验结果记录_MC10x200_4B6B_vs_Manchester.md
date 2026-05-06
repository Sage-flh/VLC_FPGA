# 4B6B vs Manchester 实验记录（单次仿真内 10 次 × 200 帧）

日期：2026-04-16

## 实验配置

- 每轮发送帧数：`N_FRAMES = 200`（每帧 payload = 1 byte，共 200 byte）
- 轮数：`MC_RUNS = 10`
- 信道参数（两方案一致）：
  - `FLIP_PPM = 6`
  - `BURST_PPM = 3`
  - `BURST_LEN = 4`
- 统计指标：
  - `BER_conditional`（仅在恢复成功帧上统计）
  - `BER_effective`（丢帧按 8bit 全错计入）
  - `FSR`（帧恢复率）

## 运行命令

### 4B6B（new_plan）

```powershell
cd d:\毕业设计\new_plan
iverilog -g2005-sv -P tb_np_system_loopback_mc.FLIP_PPM=6 -P tb_np_system_loopback_mc.BURST_PPM=3 -P tb_np_system_loopback_mc.BURST_LEN=4 -o sim_np_system_mc np_cmd_gen.v np_frame_builder_tx.v np_4b6b_enc.v np_6b4b_dec.v np_frame_parser_rx.v np_tx_ook_phy.v np_rx_frontend_sync.v np_oversample_vote.v np_vlc_tx_top.v np_vlc_tx_top_cont.v np_vlc_rx_top.v np_vlc_rx_top_osr.v tb_np_system_loopback_mc.v
vvp .\sim_np_system_mc
```

### Manchester（FPGA）

```powershell
cd d:\毕业设计\FPGA
iverilog -g2005-sv -P tb_vlc_loopback_mc.FLIP_PPM=6 -P tb_vlc_loopback_mc.BURST_PPM=3 -P tb_vlc_loopback_mc.BURST_LEN=4 -o sim_fpga_loop_mc cmd_gen.v crc8_core.v ctrl_exec.v frame_builder_tx.v frame_parser_rx.v manchester_enc.v manchester_dec.v oversample_vote.v rx_frontend_sync.v tx_phy_out.v vlc_tx_top.v vlc_rx_top.v vlc_system_top.v tb_vlc_loopback_mc.v
vvp .\sim_fpga_loop_mc
```

## 实验结果

### 4B6B（new_plan）

| 轮次 | ok/200 | FSR | BERc(ppm) | BERe(ppm) |
|---|---:|---:|---:|---:|
| 1 | 184 | 0.920 | 0 | 80000 |
| 2 | 180 | 0.900 | 0 | 100000 |
| 3 | 176 | 0.880 | 0 | 120000 |
| 4 | 188 | 0.940 | 0 | 60000 |
| 5 | 189 | 0.945 | 0 | 55000 |
| 6 | 185 | 0.925 | 0 | 75000 |
| 7 | 175 | 0.875 | 0 | 125000 |
| 8 | 186 | 0.930 | 0 | 70000 |
| 9 | 183 | 0.915 | 0 | 85000 |
| 10 | 181 | 0.905 | 0 | 95000 |
| 平均 | 182.7 | 0.913 | 0 | 86500 |

### Manchester（FPGA）

| 轮次 | ok/200 | FSR | BERc(ppm) | BERe(ppm) |
|---|---:|---:|---:|---:|
| 1 | 160 | 0.800 | 0 | 200000 |
| 2 | 139 | 0.695 | 0 | 305000 |
| 3 | 145 | 0.725 | 0 | 275000 |
| 4 | 134 | 0.670 | 0 | 330000 |
| 5 | 134 | 0.670 | 0 | 330000 |
| 6 | 140 | 0.700 | 0 | 300000 |
| 7 | 134 | 0.670 | 0 | 330000 |
| 8 | 156 | 0.780 | 0 | 220000 |
| 9 | 139 | 0.695 | 0 | 305000 |
| 10 | 152 | 0.760 | 0 | 240000 |
| 平均 | 143.3 | 0.716 | 0 | 283500 |

## 结论（本组参数）

- 在相同噪声参数下，`4B6B` 的平均 `FSR` 明显高于 `Manchester`（0.913 vs 0.716）。
- `BER_conditional` 两者均为 0（恢复成功帧中 payload 无误码），差异主要体现在丢帧，故 `BER_effective` 由 FSR 决定。
- 该结果说明本实验设置下，`4B6B` 在帧恢复鲁棒性上更优。
