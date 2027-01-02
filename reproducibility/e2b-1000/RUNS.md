# Measured E2B runs

All 12 fits completed and exported. Times are sums of measured optimizer-update intervals, in seconds. They exclude setup, checkpoint serialization, conversion, transfers, and evaluation. Loss is training cross-entropy over supervised Weave tokens. The mean weights each update by its supervised token count. Individual first and last updates contain different examples.

| Arm | Rows | GPU | Updates | Optimizer time (s) | First loss | Last loss | Token-weighted loss |
|---|---:|---|---:|---:|---:|---:|---:|
| deepseek-flash | 125 | NVIDIA A40 | 32 | 372.390 | 0.951391 | 0.050744 | 0.276913 |
| mistral-flash | 125 | NVIDIA A40 | 32 | 372.829 | 0.928044 | 0.051400 | 0.264540 |
| qwen-a3b | 125 | NVIDIA A40 | 32 | 371.901 | 0.837649 | 0.113338 | 0.272733 |
| deepseek-flash | 250 | NVIDIA A100-SXM4-80GB | 63 | 348.388 | 0.937707 | 0.011150 | 0.178990 |
| mistral-flash | 250 | NVIDIA A100-SXM4-80GB | 63 | 347.911 | 0.948348 | 0.010841 | 0.172547 |
| qwen-a3b | 250 | NVIDIA A100-SXM4-80GB | 63 | 350.311 | 0.824220 | 0.094781 | 0.181387 |
| deepseek-flash | 500 | NVIDIA A100-SXM4-80GB | 125 | 701.471 | 0.827667 | 0.050505 | 0.120118 |
| mistral-flash | 500 | NVIDIA A100-SXM4-80GB | 125 | 704.237 | 0.683165 | 0.029729 | 0.110060 |
| qwen-a3b | 500 | NVIDIA A100-SXM4-80GB | 125 | 705.394 | 0.689668 | 0.062231 | 0.118246 |
| deepseek-flash | 1000 | NVIDIA A100-SXM4-80GB | 250 | 1400.222 | 0.817037 | 0.017102 | 0.080087 |
| mistral-flash | 1000 | NVIDIA A100-SXM4-80GB | 250 | 1406.926 | 0.862419 | 0.010368 | 0.075155 |
| qwen-a3b | 1000 | NVIDIA A100-SXM4-80GB | 250 | 1406.418 | 0.848435 | 0.015638 | 0.081215 |

Every run used seed 14627, and each logged row order and per-update token count matched the released datasets and documented ordering. See [run-metrics.json](run-metrics.json) and [run-metrics.csv](run-metrics.csv) for machine-readable counters.
