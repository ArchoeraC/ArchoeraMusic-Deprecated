@echo off
:: =============================================================================
:: Archoera Music Player - Build Launcher (Batch wrapper for PowerShell)
:: =============================================================================
chcp 65001 >nul 2>&1
setlocal

:: Check PowerShell availability
where powershell >nul 2>&1
if %errorlevel% neq 0 (
    echo [ERROR] PowerShell is required but not found.
    echo Please install PowerShell or run build.ps1 directly.
    exit /b 1
)

:: Pass all arguments to PowerShell script
powershell -ExecutionPolicy Bypass -File "%~dp0build.ps1" %*

endlocal
