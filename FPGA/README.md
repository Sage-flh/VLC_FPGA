# FPGA 目录说明（Manchester 对照链路）

## 1. 目录定位
本目录是毕业设计中的**对照方案实现**，核心链路为：
- 帧结构化封装
- Manchester 编码 + OOK 调制
- 接收端同步、过采样判决、Manchester 解码、解帧校验

它的作用是与 `new_plan`（4B6B 主方案）在统一统计口径下做性能对比。

## 2. 与毕设任务书的对应关系
- 发送端设计：`frame_builder_tx.v`（帧结构 + CRC）
- 线路编码：`manchester_enc.v` / `manchester_dec.v`
- 信道与干扰仿真：由 TB 注入（随机翻转、突发翻转、SNR 扫描）
- 接收前端：`rx_frontend_sync.v` + `oversample_vote.v`
- 帧同步与校验：`frame_parser_rx.v`（含 SFD、CRC 校验）
- 评估指标：TB 输出 BER/FSR 等统计

## 3. 关键模块
- `cmd_gen.v`：产生测试输入命令
- `frame_builder_tx.v`：构帧（Preamble/SFD/LEN/TYPE/SEQ/PAYLOAD/CRC）
- `manchester_enc.v`：Manchester 编码
- `tx_phy_out.v`：OOK 物理层抽象输出
- `rx_frontend_sync.v`：输入同步与去毛刺
- `oversample_vote.v`：过采样多数判决
- `manchester_dec.v`：Manchester 解码
- `frame_parser_rx.v`：解帧 + CRC 校验 + 调试信号
- `vlc_tx_top.v / vlc_rx_top.v / vlc_system_top.v`：收发与系统顶层

## 4. Testbench
- `tb_vlc_tx_top.v`：发送链路单测
- `tb_vlc_rx_top.v`：接收链路单测
- `tb_vlc_system_top.v`：系统连通性验证
- `tb_vlc_loopback.v`：clean/noisy 回环统计
- `tb_vlc_loopback_mc.v`：Monte Carlo 扫描
- `tb_vlc_loopback_snr_mc.v`：SNR 扫描

## 5. 常用运行方式
在 `D:\毕业设计\FPGA`：

```powershell
powershell -ExecutionPolicy Bypass -File .\iverilog_run_newplan_manchester.ps1
```

如果要与 4B6B 做统一 SNR 对比，使用根目录脚本：

```powershell
cd D:\毕业设计
powershell -ExecutionPolicy Bypass -File .\run_snr_sweep_4b6b_vs_manchester.ps1 -MC_RUNS 10
```

## 6. 输出结果口径
- `BERc`：条件误码率（仅统计成功恢复帧）
- `BERe`：有效误码率（按总发送折算，包含丢帧影响）
- `FSR`：帧恢复率（成功解帧比例）

## 7. 与其他目录联动
- 主方案：`../new_plan/README.md`
- LMS 方案：`../new_plan_lms/README.md`
- 串口上板方案：`../new_plan_uart/README.md`
- 全局说明：`../README_项目总览.md`
