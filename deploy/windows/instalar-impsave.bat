@echo off
setlocal

:: Verifica privilegios de Administrador e eleva automaticamente via UAC
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo Solicitando permissao de Administrador...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

echo Iniciando instalacao do Imp Save...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-impsave.ps1" %*

if %errorLevel% neq 0 (
    echo.
    echo Ocorreu um erro durante a instalacao. Verifique a mensagem acima.
    pause
    exit /b %errorLevel%
)

pause
