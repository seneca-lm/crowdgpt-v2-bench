# CrowdGPT v2 — Offline GPU / RTX Benchmark Suite

100% offline GPU benchmark package for testing **CrowdGPT v2**'s pure-Rust GPU training engine (CUDA + cuBLASLt + cuDNN 9 FlashAttention + Vulkan/DX12 comparison + optional `cg-bench` kernel & numerical parity diagnostics) on NVIDIA RTX 30/40/50-series and other GPUs.

## Privacy & Safety
- **100% offline:** Connects to no servers and uploads no data.
- **No PII logged:** No passwords, hostnames, IP addresses, or usernames are written to the report.
- **Transparent output:** Generates a single human-readable `rtx_benchmark_report.txt` file in your current directory so you can inspect it before sending it back.

---

## Option A — 1-Line CLI Runner (Recommended)

Downloads the release package into a temporary folder, runs the offline GPU benchmark with live progress & ETA, copies `rtx_benchmark_report.txt` into your current folder, and cleans up automatically.

### Windows (PowerShell)
```powershell
irm https://github.com/seneca-lm/crowdgpt-v2-bench/releases/latest/download/bench-win.ps1 | iex
```
Quick run (~1 minute):
```powershell
& ([scriptblock]::Create((irm https://github.com/seneca-lm/crowdgpt-v2-bench/releases/latest/download/bench-win.ps1))) -Quick
```

### Linux (Bash, Ubuntu 24.04+ / glibc 2.39+)
```bash
curl -fsSL https://github.com/seneca-lm/crowdgpt-v2-bench/releases/latest/download/bench-linux.sh | bash
```
Quick run (~1 minute):
```bash
curl -fsSL https://github.com/seneca-lm/crowdgpt-v2-bench/releases/latest/download/bench-linux.sh | bash -s -- --quick
```

---

## Option B — Manual ZIP Download

Download the ZIP directly from [Releases](https://github.com/seneca-lm/crowdgpt-v2-bench/releases/latest):

- **Windows (`crowdgpt-v2-rtx-benchmark-windows.zip`, ~139 MB):**
  1. Extract the entire ZIP to a normal folder (do not run from inside the ZIP).
  2. Double-click `run_rtx_benchmark.bat`.
  3. Wait ~2–4 minutes and send back `rtx_benchmark_report.txt`.
- **Linux (`crowdgpt-v2-rtx-benchmark-linux.zip`, ~154 MB, glibc 2.39+):**
  1. Extract the ZIP and open a terminal in the folder.
  2. Run `chmod +x run_rtx_benchmark.sh && ./run_rtx_benchmark.sh`.
  3. Wait ~2–4 minutes and send back `rtx_benchmark_report.txt`.

## Optional Flags
| Flag (Windows / Linux) | Description |
| :--- | :--- |
| `-Quick` / `--quick` | Shorter ~1 minute benchmark run |
| `-SkipDiag` / `--skip-diag` | Skip optional `cg-bench` kernel & numerical parity diagnostics |
| `-VulkanOnly` / `--vulkan-only` | Skip CUDA and benchmark Vulkan/DX12 only |

## Notes for NVIDIA RTX GPUs
- Automatically discovers CUDA 12 (`nvrtc`), cuBLAS 12, and cuDNN 9 libraries from `CUDA_PATH`, standard NVIDIA Toolkit paths, PyTorch / CrowdGPT v1.7 environments, or an optional local `cuda_libs` folder.
- If CUDA 12 runtime libraries are not installed, the script explains why and automatically falls back to Vulkan.
- On RTX 30/40/50-series GPUs with cuDNN 9 present, `cg-bench diag` also verifies cuDNN 9 GQA FlashAttention forward+backward numerical parity and compares cuDNN 9 vs. CubeCL FlashAttention throughput.