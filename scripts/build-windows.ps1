# Habitlist Windows Desktop Build Script
#
# IMPORTANT: This script must be run from a Windows path, not a WSL/UNC path.
# Either:
#   1. Clone the repo on Windows: git clone https://codeberg.org/ellyxir/habitlist.git
#   2. Or copy from WSL: Copy-Item -Recurse \\wsl.localhost\NixOS\path\to\habitlist C:\projects\
#
# Then run: .\scripts\build-windows.ps1

$ErrorActionPreference = "Stop"

Write-Host "=== Habitlist Windows Desktop Build ===" -ForegroundColor Cyan

# Check if we're on a UNC path
if ($PWD.Path -like "\\*") {
    Write-Host "`nERROR: Cannot build from a UNC/network path" -ForegroundColor Red
    Write-Host "Windows tools don't support WSL paths directly.`n" -ForegroundColor Gray
    Write-Host "Options:" -ForegroundColor Yellow
    Write-Host "  1. Clone on Windows:" -ForegroundColor White
    Write-Host "     git clone https://codeberg.org/ellyxir/habitlist.git C:\projects\habitlist" -ForegroundColor Gray
    Write-Host "     cd C:\projects\habitlist" -ForegroundColor Gray
    Write-Host "     .\scripts\build-windows.ps1`n" -ForegroundColor Gray
    Write-Host "  2. Copy from WSL:" -ForegroundColor White
    Write-Host "     Copy-Item -Recurse \\wsl.localhost\... C:\projects\" -ForegroundColor Gray
    Write-Host "     cd C:\projects\habitlist" -ForegroundColor Gray
    Write-Host "     .\scripts\build-windows.ps1" -ForegroundColor Gray
    exit 1
}

# Check for Erlang
Write-Host "`nChecking prerequisites..." -ForegroundColor Yellow

$erlang = Get-Command erl -ErrorAction SilentlyContinue
if (-not $erlang) {
    Write-Host "ERROR: Erlang not found in PATH" -ForegroundColor Red
    Write-Host "Install with: winget install Erlang.ErlangOTP" -ForegroundColor Gray
    Write-Host "Or download from: https://www.erlang.org/downloads" -ForegroundColor Gray
    exit 1
}
$erlVersion = & erl -eval "io:format('~s', [erlang:system_info(otp_release)]), halt()." -noshell 2>$null
Write-Host "  Erlang OTP $erlVersion" -ForegroundColor Green

# Check for Elixir
$elixir = Get-Command elixir -ErrorAction SilentlyContinue
if (-not $elixir) {
    Write-Host "ERROR: Elixir not found in PATH" -ForegroundColor Red
    Write-Host "Download from: https://elixir-lang.org/install.html#windows" -ForegroundColor Gray
    exit 1
}
$elixirVersion = (& elixir --version | Select-String "Elixir").ToString().Trim()
Write-Host "  $elixirVersion" -ForegroundColor Green

# Check for and set up Visual C++ Build Tools
$vsWhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vcvarsPath = $null
if (Test-Path $vsWhere) {
    $vsPath = & $vsWhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath 2>$null
    if ($vsPath) {
        $vcvarsPath = Join-Path $vsPath "VC\Auxiliary\Build\vcvars64.bat"
        if (Test-Path $vcvarsPath) {
            Write-Host "  Visual C++ Build Tools found" -ForegroundColor Green
            Write-Host "  Setting up build environment..." -ForegroundColor Gray
            # Import VS environment variables
            cmd /c "`"$vcvarsPath`" >nul 2>&1 && set" | ForEach-Object {
                if ($_ -match '^([^=]+)=(.*)') {
                    [System.Environment]::SetEnvironmentVariable($matches[1], $matches[2])
                }
            }
        }
    }
}
if (-not $vcvarsPath -or -not (Test-Path $vcvarsPath)) {
    Write-Host "WARNING: Visual C++ Build Tools not detected" -ForegroundColor Yellow
    Write-Host "  NIF compilation may fail. Install with:" -ForegroundColor Gray
    Write-Host "  winget install Microsoft.VisualStudio.2022.BuildTools" -ForegroundColor Gray
    Write-Host "  Then add C++ workload via Visual Studio Installer" -ForegroundColor Gray
}

# Get dependencies
Write-Host "`nFetching dependencies..." -ForegroundColor Yellow
& mix local.hex --force --if-missing
& mix deps.get
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Failed to fetch dependencies" -ForegroundColor Red
    exit 1
}

# Compile
Write-Host "`nCompiling..." -ForegroundColor Yellow
& mix compile
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Compilation failed" -ForegroundColor Red
    exit 1
}

Write-Host "`n=== Build successful! ===" -ForegroundColor Green
Write-Host "`nTo run the desktop app:" -ForegroundColor Cyan
Write-Host '  .\scripts\run-desktop.ps1' -ForegroundColor White
Write-Host "`nData will be stored in:" -ForegroundColor Cyan
Write-Host "  $env:LOCALAPPDATA\habitlist\" -ForegroundColor White
