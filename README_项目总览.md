# 项目总览（毕业设计联动文档）

## 1. 项目目标
课题：基于 FPGA 的实时可见光控制系统设计与实现。

当前技术主线：
1. 主方案：4B6B + OOK + 粗同步/SFD 二次确认 + CRC
2. 对照方案：Manchester + OOK
3. 增强方案：4B6B + LMS 均衡（对比 ON/OFF）
4. 工程验证：UART 输入输出上板数字回环

## 2. 目录角色映射
- `FPGA/`：Manchester 对照链路（Verilog）
  - 见：`FPGA/README.md`
- `new_plan/`：4B6B 主链路（Verilog + MATLAB）
  - 见：`new_plan/README.md`
- `new_plan_lms/`：4B6B + LMS 均衡链路
  - 见：`new_plan_lms/README.md`
- `new_plan_uart/`：串口上板版本
  - 见：`new_plan_uart/README.md`

## 3. 结果文档联动
- SNR 对比报告：`snr_sweep_report_4b6b_vs_manchester.md`
- 噪声扫描报告：`noise_sweep_report_4b6b_vs_manchester.md`
- LMS 中文记录：`new_plan_lms/实验结果记录_4B6B_LMS开关对比.md`
- 历史统计记录：`实验结果记录_MC10x200_4B6B_vs_Manchester.md`
- 运行命令总表：`三方案仿真指令清单.md`
- 对话衔接总览：`毕设对话衔接总览.md`

## 4. 当前建议阅读顺序
1. 先看本文件明确全局关系
2. 再看 `new_plan/README.md`（主链路）
3. 再看 `FPGA/README.md`（对照）
4. 再看 `new_plan_lms/README.md`（均衡）
5. 最后看 `new_plan_uart/README.md`（上板）

## 5. 论文叙事建议（与目录对应）
1. 系统方案：以 `new_plan` 为主
2. 编码对比：`new_plan` vs `FPGA`
3. 均衡提升：`new_plan_lms`
4. 工程验证：`new_plan_uart`

## 6. 维护规则
- 每次代码改动后，同步更新对应子目录 `README.md`
- 结果口径统一使用：`BERc / BERe / FSR`
- 结论文档优先维护中文版本，避免中英文重复冲突

