# new_plan_lms 目录说明（4B6B + LMS 均衡）

## 1. 目录定位
本目录是在 `new_plan` 主链路基础上增加 LMS 均衡能力，目标是验证：
- 在存在 ISI（码间串扰）时
- **LMS ON** 相比 **LMS OFF** 的性能提升

该目录是毕业设计中“均衡算法”章节的主证据来源。

## 2. 设计范围
- 编码方案：4B6B（不使用 Manchester）
- 调制：OOK
- 接收：过采样判决 + 解帧校验
- 均衡：LMS 3 抽头（Verilog 定点实现）

## 3. 关键文件
### 3.1 Verilog
- `np_eq_lms3.v`：LMS 均衡核心
- `np_oversample_metric.v`：软度量相关处理
- `np_vlc_rx_top_osr.v`：包含均衡开关的接收顶层
- `tb_np_system_loopback_mc.v`：MC + ON/OFF 对比主 TB

### 3.2 MATLAB
- `vlc_compare_eq_on_off_lms.m`：LMS 对照仿真脚本

### 3.3 结果文件
- `snr_sweep_results_4b6b_lms_on_off.csv`
- `noise_sweep_results_4b6b_lms_on_off.csv`
- `isi_sweep_results_4b6b_lms_on_off.csv`
- `matlab_snr_sweep_results_4b6b_lms_on_off.csv`
- `matlab_isi_sweep_results_4b6b_lms_on_off.csv`
- `实验结果记录_4B6B_LMS开关对比.md`

## 4. 实验口径说明
- ON/OFF 必须走同一前端路径，仅均衡模块开关不同
- 训练与评估窗口分离，避免统计污染
- 主结论以 `BERe + FSR` 为准，不只看 `BERc`

## 5. 运行脚本（根目录）
```powershell
cd D:\毕业设计
powershell -ExecutionPolicy Bypass -File .\run_noise_sweep_4b6b_lms_on_off.ps1 -MC_RUNS 10
powershell -ExecutionPolicy Bypass -File .\run_isi_sweep_4b6b_lms_on_off.ps1 -MC_RUNS 10
powershell -ExecutionPolicy Bypass -File .\run_snr_sweep_4b6b_lms_on_off.ps1 -MC_RUNS 10
```

## 6. 本目录在毕设中的作用
- 证明“在有码间串扰时，均衡可提升恢复能力”
- 为论文“算法改进与工程效果”提供直接结果
- 与 `new_plan` 基线构成“扩展方案”关系

## 7. 联动文档
- 主链路：`../new_plan/README.md`
- 全局命令：`../三方案仿真指令清单.md`
- 项目总览：`../README_项目总览.md`
