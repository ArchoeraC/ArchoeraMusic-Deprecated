#!/usr/bin/env pwsh
# Archoera Music Player - Setup and Fix Script

Write-Host "Archoera Music Player - Setup Script" -ForegroundColor Cyan
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""

# Set error action preference
$ErrorActionPreference = "Stop"

# Function to check if command exists
function Test-Command($command) {
    return $null -ne (Get-Command $command -ErrorAction SilentlyContinue)
}

# Check prerequisites
Write-Host "Checking prerequisites..." -ForegroundColor Yellow

$prerequisites = @{
    "Flutter" = "flutter"
    "Node.js" = "node"
    "pnpm" = "pnpm"
    "Cargo" = "cargo"
    "CMake" = "cmake"
}

$missing = @()
foreach ($prereq in $prerequisites.GetEnumerator()) {
    if (Test-Command $prereq.Value) {
        Write-Host "  ✓ $($prereq.Key)" -ForegroundColor Green
    } else {
        Write-Host "  ✗ $($prereq.Key)" -ForegroundColor Red
        $missing += $prereq.Key
    }
}

if ($missing.Count -gt 0) {
    Write-Host ""
    Write-Host "Missing prerequisites: $($missing -join ', ')" -ForegroundColor Red
    Write-Host "Please install the missing tools and try again." -ForegroundColor Yellow
    exit 1
}

Write-Host ""
Write-Host "Installing dependencies..." -ForegroundColor Yellow

# Install Flutter dependencies
Write-Host "  Installing Flutter dependencies..." -ForegroundColor Cyan
Set-Location flutter_frontend
flutter pub get
Set-Location ..

# Install Node.js dependencies
Write-Host "  Installing Node.js dependencies..." -ForegroundColor Cyan
Set-Location nodejs_api
pnpm install
Set-Location ..

# Build C++ core
Write-Host "  Building C++ core..." -ForegroundColor Cyan
Set-Location core_cpp
if (-not (Test-Path "build")) {
    New-Item -ItemType Directory -Path "build" | Out-Null
}
Set-Location build
cmake .. -G "Visual Studio 17 2022"
cmake --build . --config Debug
Set-Location ..
Set-Location ..

# Build Rust downloader
Write-Host "  Building Rust downloader..." -ForegroundColor Cyan
Set-Location rust_downloader
cargo build --release
Set-Location ..

Write-Host ""
Write-Host "Setup completed successfully!" -ForegroundColor Green
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "  1. Start API service: cd nodejs_api && pnpm dev" -ForegroundColor White
Write-Host "  2. Run Flutter app: cd flutter_frontend && flutter run" -ForegroundColor White
Write-Host ""
