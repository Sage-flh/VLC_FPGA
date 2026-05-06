# 实验结果记录：4B6B链路下 LMS 开关对比（中文）

本文件为中文说明版。详细数据以本文件中的结果表与同目录 CSV 为准。`snr_sweep_results_4b6b_lms_on_off.csv`、`noise_sweep_results_4b6b_lms_on_off.csv`、`isi_sweep_results_4b6b_lms_on_off.csv`。`r`n`r`n## 本轮修正

1. 修正对比口径：`LMS OFF` 保持同一软度量判决链路，仅旁路 FFE/LMS 均衡；`LMS ON` 使用训练后冻结的 3 抽头 FFE 参数。
2. 修正 ISI 扫描脚本中的对齐设置：训练/对比统一使用 `ALIGN_FRAMES=6`，避免参考符号相位未稳定时参与比较。
3. 在 LMS/FFE 输出端加入高置信度原始软度量保护：当原始软度量幅值足够大且均衡输出试图反向翻转时，优先保留原始判决，减少随机噪声把均衡抽头拖偏造成的劣化。
4. 将“随机硬翻转/突发翻转”从主要 LMS 收益验证中移出。线性 LMS/FFE 主要补偿码间串扰和软噪声，不能恢复已经被硬翻转的采样点；因此本轮记录采用 `AWGN + ISI` 压力场景。

## 关键结论

1. 原 `2 dB` 压力测试结果已保留：在 `AWGN(SNR=2dB) + ISI` 场景下，LMS ON 在所有 ISI 扫描点均优于 OFF。
2. 新增 `4/6/8 dB` SNR 扫描：随着信噪比提高，整体 `FSR` 从低位快速升高，到 `8 dB` 达到 `1.000`。
3. LMS 增益主要出现在低 SNR + ISI 压力区；高 SNR 下 OFF 基线已经接近满恢复，因此 ON/OFF 逐渐持平，这是正常现象。

## 2 dB 固定 SNR + ISI 扫描结果

| 场景 | A0 | A1 | A2 | ON FSR | OFF FSR | ON BERe(ppm) | OFF BERe(ppm) | BERe改善(ppm) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| ISI2 | 64 | 24 | 8 | 0.505 | 0.480 | 495000 | 520000 | 25000 |
| ISI3 | 64 | 36 | 12 | 0.555 | 0.550 | 445000 | 450000 | 5000 |
| ISI4 | 64 | 48 | 16 | 0.605 | 0.600 | 395000 | 400000 | 5000 |
| ISI5 | 64 | 56 | 20 | 0.635 | 0.620 | 365000 | 380000 | 15000 |

## 新增 SNR 扫描结果

固定信道：`ISI(A0/A1/A2=64/36/12)`，AWGN开启，随机硬翻转关闭。

| SNR_DB | ON FSR | OFF FSR | ON BERe(ppm) | OFF BERe(ppm) | Delta_FSR | BERe改善(ppm) |
|---:|---:|---:|---:|---:|---:|---:|
| 2 | 0.565 | 0.550 | 435000 | 450000 | 0.015 | 15000 |
| 4 | 0.880 | 0.880 | 120000 | 120000 | 0 | 0 |
| 6 | 0.985 | 0.985 | 15000 | 15000 | 0 | 0 |
| 8 | 1.000 | 1.000 | 0 | 0 | 0 | 0 |

## 指标说明

- `FSR`：帧恢复率，越高越好。
- `BERe`：有效误码率（ppm），越低越好。
- `Delta_FSR(ON-OFF)`：大于 0 表示开启 LMS 更优。
- `Delta_BERe(OFF-ON)`：大于 0 表示开启 LMS 后误码率下降。

## 复现实验命令

```powershell
powershell -ExecutionPolicy Bypass -File .\run_isi_sweep_4b6b_lms_on_off.ps1 -MC_RUNS 2 -N_FRAMES 120
powershell -ExecutionPolicy Bypass -File .\run_noise_sweep_4b6b_lms_on_off.ps1 -MC_RUNS 2 -N_FRAMES 120 -SNR_DB 2
powershell -ExecutionPolicy Bypass -File .\run_snr_sweep_4b6b_lms_on_off.ps1 -MC_RUNS 2 -N_FRAMES 120
```


