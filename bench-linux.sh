#!/usr/bin/env bash
# CrowdGPT v2 - 1-Line CLI RTX / GPU Benchmark Runner (Linux)
#
# Usage:
#   ./bench-linux.sh [--quick] [--skip-diag] [--vulkan-only] [--preset v17|tiny] [--keep]
#   curl -fsSL https://github.com/seneca-lm/crowdgpt-v2-bench/releases/latest/download/bench-linux.sh | bash
#   curl -fsSL https://github.com/seneca-lm/crowdgpt-v2-bench/releases/latest/download/bench-linux.sh | bash -s -- --quick
#
# Environment overrides:
#   CG_BENCH_REPO     GitHub repository (default: seneca-lm/crowdgpt-v2-bench)
#   CG_BENCH_TAG      GitHub release tag (default: rtx-bench-v3)
#   CG_BENCH_ZIP_URL  Direct URL to crowdgpt-v2-rtx-benchmark-linux.zip
#   GITHUB_TOKEN      GitHub PAT for private release downloads (or GH_TOKEN)

set -euo pipefail

REPO="${CG_BENCH_REPO:-seneca-lm/crowdgpt-v2-bench}"
TAG="${CG_BENCH_TAG:-rtx-bench-v3}"
ZIP_URL="${CG_BENCH_ZIP_URL:-}"
TOKEN="${GITHUB_TOKEN:-${GH_TOKEN:-}}"
ASSET_NAME="crowdgpt-v2-rtx-benchmark-linux.zip"
KEEP_FILES=0
PASS_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --quick|--skip-diag|--vulkan-only)
      PASS_ARGS+=("$1")
      ;;
    --preset)
      PASS_ARGS+=("--preset" "${2:-v17}")
      shift
      ;;
    --repo)
      REPO="${2:-$REPO}"
      shift
      ;;
    --tag)
      TAG="${2:-$TAG}"
      shift
      ;;
    --zip-url)
      ZIP_URL="${2:-}"
      shift
      ;;
    --keep)
      KEEP_FILES=1
      ;;
    -h|--help)
      cat <<'EOF'
CrowdGPT v2 - RTX / GPU Benchmark CLI Installer (Linux)

Usage:
  ./bench-linux.sh [OPTIONS]

Options:
  --quick            Run the faster ~1 minute benchmark
  --skip-diag        Skip optional cg-bench kernel diagnostics
  --vulkan-only      Skip CUDA and benchmark Vulkan only
  --preset v17|tiny  Model preset (default: v17)
  --repo OWNER/REPO  Override GitHub repo (default: seneca-lm/crowdgpt-v2-bench)
  --tag TAG          Override GitHub release tag (default: rtx-bench-v3)
  --zip-url URL      Download ZIP directly from a custom URL
  --keep             Keep temporary extracted files after exit
  -h, --help         Show this help text
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $1 (use --help for usage)" >&2
      exit 1
      ;;
  esac
  shift
done

if [[ -t 1 ]]; then
  C_CYAN='\033[1;36m'; C_GREEN='\033[1;32m'; C_YELLOW='\033[1;33m'
  C_RED='\033[1;31m'; C_GRAY='\033[0;90m'; C_RESET='\033[0m'
else
  C_CYAN=''; C_GREEN=''; C_YELLOW=''; C_RED=''; C_GRAY=''; C_RESET=''
fi

if ! command -v curl >/dev/null 2>&1; then
  printf "%b[ERROR] 'curl' is required but not installed.%b\n" "$C_RED" "$C_RESET" >&2
  exit 1
fi

CALLER_DIR="$(pwd)"
WORK_DIR="$(mktemp -d -t crowdgpt-v2-rtx-bench-XXXXXX)"
ZIP_PATH="${WORK_DIR}/${ASSET_NAME}"
EXTRACT_DIR="${WORK_DIR}/pkg"
mkdir -p "$EXTRACT_DIR"

cleanup() {
  if (( KEEP_FILES == 0 )); then
    rm -rf "$WORK_DIR"
  else
    printf "%bTemporary files kept at: %s%b\n" "$C_GRAY" "$WORK_DIR" "$C_RESET"
  fi
}
trap cleanup EXIT

printf "%b======================================================================%b\n" "$C_CYAN" "$C_RESET"
printf "%b  CrowdGPT v2 - RTX / GPU Benchmark CLI Installer (Linux)%b\n" "$C_CYAN" "$C_RESET"
printf "%b======================================================================%b\n" "$C_CYAN" "$C_RESET"
printf "%b  Repository : %s (%s)%b\n" "$C_GRAY" "$REPO" "$TAG" "$C_RESET"
printf "%b  Asset      : %s%b\n\n" "$C_GRAY" "$ASSET_NAME" "$C_RESET"

download_ok=0

# 1. Explicit custom ZIP URL
if [[ -n "$ZIP_URL" ]]; then
  printf "%b[1/3] Downloading benchmark package from custom URL...%b\n" "$C_YELLOW" "$C_RESET"
  if [[ -n "$TOKEN" ]]; then
    if curl -fL --progress-bar -H "Authorization: Bearer ${TOKEN}" -o "$ZIP_PATH" "$ZIP_URL"; then
      download_ok=1
    fi
  else
    if curl -fL --progress-bar -o "$ZIP_PATH" "$ZIP_URL"; then
      download_ok=1
    fi
  fi
fi

# 2. Authenticated GitHub Releases API download (required for private repos with token)
if (( download_ok == 0 )) && [[ -n "$TOKEN" ]]; then
  printf "%b[1/3] Downloading benchmark package via GitHub API (authenticated)...%b\n" "$C_YELLOW" "$C_RESET"
  API_JSON="$(curl -fsSL \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    -H "Authorization: Bearer ${TOKEN}" \
    "https://api.github.com/repos/${REPO}/releases/tags/${TAG}" 2>/dev/null || true)"
  ASSET_API_URL=""
  if [[ -n "$API_JSON" ]] && command -v python3 >/dev/null 2>&1; then
    ASSET_API_URL="$(printf '%s' "$API_JSON" | python3 -c '
import json, sys
name = sys.argv[1]
data = json.load(sys.stdin)
for a in data.get("assets", []):
    if a.get("name") == name:
        print(a.get("url", ""))
        break
' "$ASSET_NAME" 2>/dev/null || true)"
  fi
  if [[ -n "$ASSET_API_URL" ]]; then
    if curl -fL --progress-bar \
      -H "Accept: application/octet-stream" \
      -H "Authorization: Bearer ${TOKEN}" \
      -o "$ZIP_PATH" "$ASSET_API_URL"; then
      download_ok=1
    fi
  fi
fi

# 3. Direct public GitHub Release download
if (( download_ok == 0 )); then
  PUBLIC_URL="https://github.com/${REPO}/releases/download/${TAG}/${ASSET_NAME}"
  printf "%b[1/3] Downloading benchmark package (~154 MB)...%b\n" "$C_YELLOW" "$C_RESET"
  printf "%b      URL: %s%b\n" "$C_GRAY" "$PUBLIC_URL" "$C_RESET"
  if curl -fL --progress-bar -o "$ZIP_PATH" "$PUBLIC_URL"; then
    download_ok=1
  fi
fi

# 4. Fallback to authenticated `gh` CLI (convenient for private repos)
if (( download_ok == 0 )) && command -v gh >/dev/null 2>&1; then
  printf "%b      Direct download failed; trying authenticated GitHub CLI (gh)...%b\n" "$C_YELLOW" "$C_RESET"
  if gh release download "$TAG" -R "$REPO" -p "$ASSET_NAME" -D "$WORK_DIR" --clobber; then
    download_ok=1
  fi
fi

if (( download_ok == 0 )) || [[ ! -s "$ZIP_PATH" ]]; then
  printf "\n%b[ERROR] Could not download '%s' from %s (%s).%b\n" "$C_RED" "$ASSET_NAME" "$REPO" "$TAG" "$C_RESET" >&2
  printf "%b  If the repository is private, use one of these options:%b\n" "$C_YELLOW" "$C_RESET" >&2
  printf "    1. Download the ZIP manually from https://github.com/%s/releases/tag/%s\n" "$REPO" "$TAG" >&2
  printf "    2. Set GITHUB_TOKEN and re-run:\n" >&2
  printf "         GITHUB_TOKEN='<your_pat>' ./bench-linux.sh\n" >&2
  printf "    3. Sign in with GitHub CLI ('gh auth login') and re-run ./bench-linux.sh\n" >&2
  exit 1
fi

ZIP_SIZE="$(du -h "$ZIP_PATH" | awk '{print $1}')"
printf "%b      Downloaded %s.%b\n\n" "$C_GREEN" "$ZIP_SIZE" "$C_RESET"

# Extract archive while preserving executable permissions
printf "%b[2/3] Extracting benchmark package...%b\n" "$C_YELLOW" "$C_RESET"
if command -v unzip >/dev/null 2>&1; then
  unzip -q "$ZIP_PATH" -d "$EXTRACT_DIR"
elif command -v python3 >/dev/null 2>&1; then
  python3 - "$ZIP_PATH" "$EXTRACT_DIR" <<'PY'
import os, sys, zipfile
zp, dst = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(zp, "r") as zf:
    for info in zf.infolist():
        out_path = zf.extract(info, dst)
        mode = (info.external_attr >> 16) & 0o777
        if mode and not info.is_dir():
            os.chmod(out_path, mode)
PY
else
  printf "%b[ERROR] Neither 'unzip' nor 'python3' is installed to extract the ZIP.%b\n" "$C_RED" "$C_RESET" >&2
  exit 1
fi

RUNNER_PATH="$(find "$EXTRACT_DIR" -maxdepth 2 -name "run_rtx_benchmark.sh" -type f | head -n 1)"
if [[ -z "$RUNNER_PATH" ]]; then
  printf "%b[ERROR] Could not find run_rtx_benchmark.sh inside %s.%b\n" "$C_RED" "$ASSET_NAME" "$C_RESET" >&2
  exit 1
fi
chmod +x "$RUNNER_PATH"
find "$(dirname "$RUNNER_PATH")" -maxdepth 2 -type f \( -name 'crowdgpt-client*' -o -name 'cg-bench*' \) -exec chmod +x {} + 2>/dev/null || true
printf "%b      Extracted to temporary folder.%b\n\n" "$C_GREEN" "$C_RESET"

# Run offline benchmark
printf "%b[3/3] Starting offline GPU benchmark...%b\n\n" "$C_YELLOW" "$C_RESET"
set +e
bash "$RUNNER_PATH" "${PASS_ARGS[@]+"${PASS_ARGS[@]}"}"
BENCH_RC=$?
set -e

# Copy report back to caller directory
SRC_REPORT="$(dirname "$RUNNER_PATH")/rtx_benchmark_report.txt"
if [[ -f "$SRC_REPORT" ]]; then
  DEST_REPORT="${CALLER_DIR}/rtx_benchmark_report.txt"
  if ! cp -f "$SRC_REPORT" "$DEST_REPORT" 2>/dev/null; then
    DEST_REPORT="${HOME}/rtx_benchmark_report.txt"
    cp -f "$SRC_REPORT" "$DEST_REPORT"
  fi
  printf "\n%b======================================================================%b\n" "$C_GREEN" "$C_RESET"
  printf "%b  Report copied to: %s%b\n" "$C_GREEN" "$DEST_REPORT" "$C_RESET"
  printf "%b  Please send back 'rtx_benchmark_report.txt'!%b\n" "$C_CYAN" "$C_RESET"
  printf "%b======================================================================%b\n" "$C_GREEN" "$C_RESET"
fi

exit "$BENCH_RC"
