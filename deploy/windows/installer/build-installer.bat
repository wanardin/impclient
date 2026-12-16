@echo off
setlocal

set "ISCC=%ProgramFiles(x86)%\Inno Setup 6\ISCC.exe"
if not exist "%ISCC%" set "ISCC=%ProgramFiles%\Inno Setup 6\ISCC.exe"

if not exist "%ISCC%" (
    echo [ERRO] Inno Setup 6 nao encontrado.
    echo Baixe e instale em: https://jrsoftware.org/isdl.php
    pause
    exit /b 1
)

echo Compilando ImpSave-Setup.exe...
"%ISCC%" "%~dp0imp-save-setup.iss"
if %errorlevel% neq 0 (
    echo [ERRO] Falha na compilacao do instalador.
    pause
    exit /b %errorlevel%
)

echo.
echo [OK] Instalador gerado em: %~dp0output\ImpSave-Setup.exe
pause
