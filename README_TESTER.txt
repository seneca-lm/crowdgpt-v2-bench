========================================================================
  CrowdGPT v2 - RTX / GPU Benchmark Package (100% Offline)
========================================================================

Thank you for testing! This benchmark evaluates the training throughput
and numerical correctness of CrowdGPT v2's pure-Rust GPU engine on your
graphics card.

PRIVACY & SAFETY:
- 100% offline: connects to NO servers and uploads NO data.
- No passwords, hostnames, IPs, or usernames are logged.
- You can open and inspect `rtx_benchmark_report.txt` in any text editor
  before sending it back.

HOW TO RUN (Windows):
1. Extract the entire ZIP to a normal folder (do not run from inside the ZIP).
2. Double-click `run_rtx_benchmark.bat`.
3. Wait ~2-4 minutes (live progress and estimated remaining time are shown
   in the terminal).
4. Send back the generated `rtx_benchmark_report.txt` file.

HOW TO RUN (Linux, Ubuntu 24.04+ / glibc 2.39+):
1. Extract the ZIP and open a terminal in the extracted folder.
2. Run: `chmod +x run_rtx_benchmark.sh && ./run_rtx_benchmark.sh`
3. Wait ~2-4 minutes and send back `rtx_benchmark_report.txt`.

OPTIONAL FLAGS:
- Quick run (~1 minute):
    Windows: run_rtx_benchmark.bat -Quick
    Linux:   ./run_rtx_benchmark.sh --quick
- Skip optional cg-bench kernel diagnostics:
    Windows: run_rtx_benchmark.bat -SkipDiag
    Linux:   ./run_rtx_benchmark.sh --skip-diag
- Vulkan only (skip CUDA):
    Windows: run_rtx_benchmark.bat -VulkanOnly
    Linux:   ./run_rtx_benchmark.sh --vulkan-only

NOTES FOR NVIDIA RTX GPUs (CUDA / cuBLAS / cuDNN 9):
- The script automatically discovers CUDA 12, cuBLAS, and cuDNN 9 libraries
  from CUDA_PATH, standard NVIDIA Toolkit folders, PyTorch / CrowdGPT v1.7
  environments, or an optional local `cuda_libs` folder.
- If CUDA 12 (`nvrtc64_120_0.dll` / `libnvrtc.so.12`) is not installed,
  the script explains why and automatically runs the Vulkan benchmark.
- On RTX 30/40/50-series GPUs with cuDNN 9 present, `cg-bench diag` also
  verifies cuDNN 9 GQA FlashAttention forward+backward numerical parity
  and compares cuDNN 9 vs. CubeCL FlashAttention throughput.
