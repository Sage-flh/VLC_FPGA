# Verilog SNR Sweep Report: 4B6B vs Manchester

- Time: 2026-04-27 19:59:52
- MC_RUNS per SNR point: 6
- Sigma scale: 50 / 100
- Frames per run: 200 (payload = 1 byte)
- Channel model: sample-domain AWGN-like noise, Eb/N0-style sigma scaling (aligned toward MATLAB definition)

## Result Table

| SNR(dB) | 4B6B_FSR | 4B6B_BERe(ppm) | MAN_FSR | MAN_BERe(ppm) | Delta_FSR(4B6B-MAN) | Delta_BERe(MAN-4B6B) |
|---:|---:|---:|---:|---:|---:|---:|
| 0 | 0.005 | 995000 | 0 | 1000000 | 0.005 | 5000 |
| 2 | 0.094 | 905833 | 0 | 1000000 | 0.094 | 94167 |
| 4 | 0.489 | 510833 | 0 | 1000000 | 0.489 | 489167 |
| 6 | 0.89 | 109166 | 0 | 1000000 | 0.89 | 890834 |
| 8 | 0.99 | 10000 | 0.002 | 997500 | 0.988 | 987500 |
| 10 | 1 | 0 | 0.103 | 896666 | 0.897 | 896666 |
| 12 | 1 | 0 | 0.716 | 283333 | 0.284 | 283333 |
| 14 | 1 | 0 | 0.984 | 15833 | 0.016 | 15833 |
| 16 | 1 | 0 | 1 | 0 | 0 | 0 |
| 18 | 1 | 0 | 1 | 0 | 0 | 0 |
| 20 | 1 | 0 | 1 | 0 | 0 | 0 |
