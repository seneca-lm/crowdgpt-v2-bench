<#
.SYNOPSIS
    CrowdGPT v2 - 1-Line CLI RTX / GPU Benchmark Runner (Windows)
.DESCRIPTION
    Downloads the CrowdGPT v2 Windows RTX benchmark package from GitHub Releases
    (or a custom URL), extracts it to a temporary directory, runs the offline GPU
    benchmark, saves `rtx_benchmark_report.txt` in your current directory, and cleans up.
.EXAMPLE
    # Default run (public release or with GITHUB_TOKEN / authenticated `gh` CLI)
    .\bench-win.ps1

    # Quick run (~1 minute)
    .\bench-win.ps1 -Quick

    # One-liner from PowerShell (no GitHub login required)
    irm https://github.com/seneca-lm/crowdgpt-v2-bench/releases/latest/download/bench-win.ps1 | iex
#>
param(
    [switch]$Quick,
    [switch]$SkipDiag,
    [switch]$VulkanOnly,
    [string]$Preset = "v17",
    [string]$Repo = $(if ($env:CG_BENCH_REPO) { $env:CG_BENCH_REPO } else { "seneca-lm/crowdgpt-v2-bench" }),
    [string]$Tag = $(if ($env:CG_BENCH_TAG) { $env:CG_BENCH_TAG } else { "rtx-bench-v3" }),
    [string]$ZipUrl = $env:CG_BENCH_ZIP_URL,
    [string]$Token = $(if ($env:GITHUB_TOKEN) { $env:GITHUB_TOKEN } elseif ($env:GH_TOKEN) { $env:GH_TOKEN } else { "" }),
    [string]$OutputDir = "",
    [switch]$KeepFiles
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

$AssetName = "crowdgpt-v2-rtx-benchmark-windows.zip"
$CallerDir = if (-not [string]::IsNullOrWhiteSpace($OutputDir)) { $OutputDir } else { (Get-Location).Path }
$WorkDir = Join-Path $env:TEMP ("crowdgpt-v2-rtx-bench-" + $PID)
$ZipPath = Join-Path $WorkDir $AssetName
$ExtractDir = Join-Path $WorkDir "pkg"

Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host "  CrowdGPT v2 - RTX / GPU Benchmark CLI Installer (Windows)" -ForegroundColor Cyan
Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host "  Repository : $Repo ($Tag)" -ForegroundColor DarkGray
Write-Host "  Asset      : $AssetName" -ForegroundColor DarkGray
Write-Host ""

function Invoke-FileDownload([string]$Url, [string]$DestPath, [hashtable]$Headers = @{}) {
    $curlCmd = Get-Command "curl.exe" -ErrorAction SilentlyContinue
    if ($curlCmd) {
        $curlArgs = @("-fL", "--progress-bar", "-o", $DestPath)
        foreach ($k in $Headers.Keys) {
            $curlArgs += @("-H", "${k}: $($Headers[$k])")
        }
        $curlArgs += $Url
        & $curlCmd.Source @curlArgs
        if ($LASTEXITCODE -eq 0 -and (Test-Path $DestPath -ErrorAction SilentlyContinue) -and (Get-Item $DestPath).Length -gt 1024) {
            return $true
        }
        Remove-Item -Path $DestPath -Force -ErrorAction SilentlyContinue
        return $false
    }
    try {
        Invoke-WebRequest -Uri $Url -OutFile $DestPath -Headers $Headers -UseBasicParsing
        return ((Test-Path $DestPath -ErrorAction SilentlyContinue) -and (Get-Item $DestPath).Length -gt 1024)
    } catch {
        Remove-Item -Path $DestPath -Force -ErrorAction SilentlyContinue
        return $false
    }
}

try {
    New-Item -ItemType Directory -Path $ExtractDir -Force | Out-Null

    $downloaded = $false

    # 1. Explicit direct ZIP URL
    if (-not [string]::IsNullOrWhiteSpace($ZipUrl)) {
        Write-Host "[1/3] Downloading benchmark package from custom URL..." -ForegroundColor Yellow
        $hdrs = @{ "User-Agent" = "crowdgpt-v2-bench-cli" }
        if (-not [string]::IsNullOrWhiteSpace($Token)) {
            $hdrs["Authorization"] = "Bearer $Token"
        }
        $downloaded = Invoke-FileDownload -Url $ZipUrl -DestPath $ZipPath -Headers $hdrs
    }

    # 2. Authenticated GitHub Releases API download (required for private repos with token)
    if (-not $downloaded -and -not [string]::IsNullOrWhiteSpace($Token)) {
        Write-Host "[1/3] Downloading benchmark package via GitHub API (authenticated)..." -ForegroundColor Yellow
        try {
            $apiHeaders = @{
                "Accept"               = "application/vnd.github+json"
                "X-GitHub-Api-Version" = "2022-11-28"
                "User-Agent"           = "crowdgpt-v2-bench-cli"
                "Authorization"        = "Bearer $Token"
            }
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/tags/$Tag" -Headers $apiHeaders -UseBasicParsing
            $asset = $rel.assets | Where-Object { $_.name -eq $AssetName } | Select-Object -First 1
            if ($asset) {
                $dlHeaders = @{
                    "Accept"        = "application/octet-stream"
                    "User-Agent"    = "crowdgpt-v2-bench-cli"
                    "Authorization" = "Bearer $Token"
                }
                $downloaded = Invoke-FileDownload -Url $asset.url -DestPath $ZipPath -Headers $dlHeaders
            }
        } catch {
            Write-Host "      GitHub API lookup failed: $($_.Exception.Message)" -ForegroundColor DarkYellow
        }
    }

    # 3. Direct public GitHub Release download
    if (-not $downloaded) {
        $publicUrl = "https://github.com/$Repo/releases/download/$Tag/$AssetName"
        Write-Host "[1/3] Downloading benchmark package (~139 MB)..." -ForegroundColor Yellow
        Write-Host "      URL: $publicUrl" -ForegroundColor DarkGray
        $downloaded = Invoke-FileDownload -Url $publicUrl -DestPath $ZipPath -Headers @{ "User-Agent" = "crowdgpt-v2-bench-cli" }
    }

    # 4. Fallback to authenticated `gh` CLI (convenient for private repos)
    if (-not $downloaded) {
        $ghCmd = Get-Command "gh" -ErrorAction SilentlyContinue
        if ($ghCmd) {
            Write-Host "      Direct download returned an error; trying authenticated GitHub CLI (gh)..." -ForegroundColor Yellow
            & $ghCmd.Source release download $Tag -R $Repo -p $AssetName -D $WorkDir --clobber
            if ($LASTEXITCODE -eq 0 -and (Test-Path $ZipPath -ErrorAction SilentlyContinue)) {
                $downloaded = $true
            }
        }
    }

    if (-not $downloaded) {
        Write-Host ""
        Write-Host "[ERROR] Could not download '$AssetName' from $Repo ($Tag)." -ForegroundColor Red
        Write-Host "  If the repository is private, use one of these options:" -ForegroundColor Yellow
        Write-Host "    1. Download the ZIP manually from https://github.com/$Repo/releases/tag/$Tag" -ForegroundColor White
        Write-Host "    2. Set a GitHub token and re-run:" -ForegroundColor White
        Write-Host "         `$env:GITHUB_TOKEN = '<your_pat>'; .\bench-win.ps1" -ForegroundColor Gray
        Write-Host "    3. Sign in with GitHub CLI ('gh auth login') and re-run .\bench-win.ps1" -ForegroundColor White
        if ($MyInvocation.MyCommand.Path) { exit 1 } else { return }
    }

    $zipMiB = [Math]::Round((Get-Item $ZipPath).Length / 1MB, 1)
    Write-Host "      Downloaded $zipMiB MiB." -ForegroundColor Green
    Write-Host ""

    # Extract archive
    Write-Host "[2/3] Extracting benchmark package..." -ForegroundColor Yellow
    $tarCmd = Get-Command "tar.exe" -ErrorAction SilentlyContinue
    $extracted = $false
    if ($tarCmd) {
        & $tarCmd.Source -xf $ZipPath -C $ExtractDir
        if ($LASTEXITCODE -eq 0) { $extracted = $true }
    }
    if (-not $extracted) {
        Expand-Archive -Path $ZipPath -DestinationPath $ExtractDir -Force
    }

    $runnerPath = Join-Path $ExtractDir "run_rtx_benchmark.ps1"
    if (-not (Test-Path $runnerPath -ErrorAction SilentlyContinue)) {
        $found = Get-ChildItem -Path $ExtractDir -Filter "run_rtx_benchmark.ps1" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) { $runnerPath = $found.FullName }
    }
    if (-not (Test-Path $runnerPath -ErrorAction SilentlyContinue)) {
        throw "Could not find run_rtx_benchmark.ps1 inside $AssetName."
    }

    Write-Host "      Extracted to temporary folder." -ForegroundColor Green
    Write-Host ""

    # Execute benchmark (reset ErrorActionPreference so non-terminating probe errors never abort)
    Write-Host "[3/3] Starting offline GPU benchmark..." -ForegroundColor Yellow
    Write-Host ""
    $runParams = @{ Preset = $Preset }
    if ($Quick)      { $runParams["Quick"]      = $true }
    if ($SkipDiag)   { $runParams["SkipDiag"]   = $true }
    if ($VulkanOnly) { $runParams["VulkanOnly"] = $true }

    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        & $runnerPath @runParams
        $benchRc = $LASTEXITCODE
    } catch {
        Write-Host ""
        Write-Host ("[ERROR] Benchmark runner exception at {0}:{1}: {2}" -f $_.InvocationInfo.ScriptName, $_.InvocationInfo.ScriptLineNumber, $_.Exception.Message) -ForegroundColor Red
        $benchRc = 1
    } finally {
        $ErrorActionPreference = $prevEap
    }

    # Copy report back to caller directory
    $srcReport = Join-Path (Split-Path -Parent $runnerPath) "rtx_benchmark_report.txt"
    if (Test-Path $srcReport -ErrorAction SilentlyContinue) {
        $destReport = Join-Path $CallerDir "rtx_benchmark_report.txt"
        try {
            Copy-Item -Path $srcReport -Destination $destReport -Force
        } catch {
            $fallbackDir = Join-Path $env:USERPROFILE "Desktop"
            if (-not (Test-Path $fallbackDir -ErrorAction SilentlyContinue)) { $fallbackDir = $env:USERPROFILE }
            $destReport = Join-Path $fallbackDir "rtx_benchmark_report.txt"
            Copy-Item -Path $srcReport -Destination $destReport -Force
        }
        Write-Host ""
        Write-Host "======================================================================" -ForegroundColor Green
        Write-Host "  Report copied to: $destReport" -ForegroundColor Green
        Write-Host "  Please send back 'rtx_benchmark_report.txt'!" -ForegroundColor Cyan
        Write-Host "======================================================================" -ForegroundColor Green
    }

    if ($null -ne $benchRc -and $benchRc -ne 0) {
        if ($MyInvocation.MyCommand.Path) { exit $benchRc } else { return }
    }
} finally {
    if (-not $KeepFiles) {
        Remove-Item -Path $WorkDir -Recurse -Force -ErrorAction SilentlyContinue
    } else {
        Write-Host "Temporary files kept at: $WorkDir" -ForegroundColor DarkGray
    }
}
