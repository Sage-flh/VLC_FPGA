# new_plan 目录说明（4B6B 主方案）

## 1. 目录定位
本目录是毕业设计的**主数字链路方案**，核心为：
- 4B6B 编码
- OOK 调制
- 接收端“粗同步 + SFD 二次确认”
- 过采样多数判决
- 解帧与 CRC 校验

该目录用于完成：
1. MATLAB 层面对比与参数验证
2. Verilog 层完整链路仿真与 BER/FSR 统计

## 2. 与毕设任务书对应
- 帧结构化封装：`np_frame_builder_tx.v`
- 线路编码：`np_4b6b_enc.v` / `np_6b4b_dec.v`
- 信道干扰建模：TB 中噪声注入 + SNR 扫描
- 接收前端：`np_rx_frontend_sync.v` + `np_oversample_vote.v`
- 帧同步升级：`np_frame_parser_rx.v`（前导检测 + SFD 确认 + CRC）
- 控制链路闭环：系统级回环 TB

## 3. 帧与链路设计
帧格式：
- `Preamble + SFD + LEN + TYPE/SEQ + PAYLOAD + CRC8`

链路流程：
1. `np_cmd_gen.v` 产生数据
2. `np_frame_builder_tx.v` 组帧
3. `np_4b6b_enc.v` 编码
4. `np_tx_ook_phy.v` OOK 输出
5. `np_rx_frontend_sync.v` 同步/去毛刺
6. `np_oversample_vote.v` 过采样判决
7. `np_6b4b_dec.v` 译码
8. `np_frame_parser_rx.v` 解帧 + CRC

## 4. 顶层与 TB
### 4.1 顶层
- `np_vlc_tx_top.v`
- `np_vlc_tx_top_cont.v`
- `np_vlc_rx_top.v`
- `np_vlc_rx_top_osr.v`

### 4.2 Testbench
- `tb_np_tx_top.v`：发送链路
- `tb_np_rx_top.v`：接收链路
- `tb_np_loopback.v`：基础回环
- `tb_np_system_loopback.v`：系统级回环
- `tb_np_system_loopback_mc.v`：MC 扫描
- `tb_np_system_loopback_snr_mc.v`：SNR 扫描

## 5. MATLAB 脚本
- `vlc_compare_4b6b_vs_manchester.m`：编码方案对比
- `vlc_compare_eq_on_off.m`：固定均衡 ON/OFF 对比（历史分支参考）

## 6. 运行方式
```powershell
cd D:\毕业设计\new_plan
powershell -ExecutionPolicy Bypass -File .\iverilog_np_run.ps1
```

全局 SNR 对比：
```powershell
cd D:\毕业设计
powershell -ExecutionPolicy Bypass -File .\run_snr_sweep_4b6b_vs_manchester.ps1 -MC_RUNS 10
```

## 7. 指标定义
- `BERc`：条件误码率
- `BERe`：有效误码率（推荐主指标）
- `FSR`：帧恢复率

## 8. 本目录在毕设中的作用
- 作为最终论文中的主实现链路
- 提供与 Manchester 对照的核心证据
- 为 LMS 扩展（`new_plan_lms`）提供基线

## 9. 联动文档
- `../FPGA/README.md`（Manchester 对照）
- `../new_plan_lms/README.md`（LMS 增强）
- `../new_plan_uart/README.md`（串口上板）
- `../三方案仿真指令清单.md`
- `../README_项目总览.md`
