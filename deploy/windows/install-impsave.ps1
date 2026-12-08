<#
.SYNOPSIS
    Instalador automatizado do Imp Save (Duplicati + interface personalizada ngclient) para Windows.

.DESCRIPTION
    1. Verifica se ja existe uma instalacao do Duplicati no computador e oferece:
       [1] Desinstalar completamente e fazer uma instalacao limpa do Imp Save
       [2] Encerrar o processo de instalacao
    2. Instala o Duplicati via MSI (duplicati*.msi na mesma pasta ou via -MsiPath).
    3. Instala o build de producao do Imp Save (dist/ngclient/browser) em C:\ImpSave\webroot\ngclient
       e tambem substitui o ngclient padrao da instalacao.
    4. Configura e inicia o servico Windows do Duplicati com --webservice-webroot e cria o atalho "Imp Save".

.EXAMPLE
    .\install-impsave.ps1
    .\install-impsave.ps1 -MsiPath ".\duplicati-2.4.1.2.msi" -Port 8200
#>

#Requires -RunAsAdministrator

[CmdletBinding()]
param(
    [string]$MsiPath = "",
    [string]$FrontendSource = "",
    [string]$WebrootBase = "C:\ImpSave\webroot",
    [int]$Port = 8200,
    [switch]$SkipServiceInstall,
    [switch]$SkipDesktopShortcut
)

$ErrorActionPreference = "Stop"

$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
if ([string]::IsNullOrWhiteSpace($FrontendSource)) {
    $FrontendSource = Join-Path $ScriptDir "ngclient"
}

function Write-Step([string]$Message) {
    Write-Host "`n==> $Message" -ForegroundColor Green
}

function Write-Info([string]$Message) {
    Write-Host "    $Message" -ForegroundColor Gray
}

function Write-Warn([string]$Message) {
    Write-Host "    [AVISO] $Message" -ForegroundColor Yellow
}

function Stop-DuplicatiProcessesAndService {
    $svc = Get-Service -Name "Duplicati" -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -ne "Stopped") {
        Write-Info "Parando servico Duplicati..."
        Stop-Service -Name "Duplicati" -Force -ErrorAction SilentlyContinue
        try {
            $svc.WaitForStatus("Stopped", [TimeSpan]::FromSeconds(20))
        } catch {
            Write-Warn "O servico demorou para parar; forcando encerramento dos processos."
        }
    }

    Get-Process -Name "Duplicati.GUI.TrayIcon", "Duplicati.Server", "Duplicati.WindowsService" -ErrorAction SilentlyContinue |
        ForEach-Object {
            Write-Info "Encerrando processo $($_.Name) (PID $($_.Id))..."
            Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue
        }
}

function Find-DuplicatiInstallDir {
    $candidates = @(
        "C:\Program Files\Duplicati 2",
        "C:\Program Files (x86)\Duplicati 2",
        (Join-Path $env:ProgramFiles "Duplicati 2")
    ) | Select-Object -Unique

    foreach ($dir in $candidates) {
        if ((Test-Path (Join-Path $dir "Duplicati.Server.exe")) -or (Test-Path (Join-Path $dir "Duplicati.WindowsService.exe"))) {
            return $dir
        }
    }
    return $null
}

function Find-DuplicatiRegistryEntries {
    $regPaths = @(
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    $entries = @()
    foreach ($path in $regPaths) {
        $items = Get-ItemProperty -Path $path -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like "*Duplicati*" }
        if ($items) {
            $entries += $items
        }
    }
    return $entries
}

function Uninstall-ExistingDuplicati {
    Write-Step "Desinstalando completamente o Duplicati existente..."
    Stop-DuplicatiProcessesAndService

    # 1. Remover servico Windows
    $existingDir = Find-DuplicatiInstallDir
    $existingSvc = Get-Service -Name "Duplicati" -ErrorAction SilentlyContinue
    if ($existingSvc) {
        if ($existingDir -and (Test-Path (Join-Path $existingDir "Duplicati.WindowsService.exe"))) {
            Write-Info "Removendo servico via Duplicati.WindowsService.exe..."
            & (Join-Path $existingDir "Duplicati.WindowsService.exe") uninstall | Out-Null
            Start-Sleep -Seconds 2
        }
        $stillSvc = Get-Service -Name "Duplicati" -ErrorAction SilentlyContinue
        if ($stillSvc) {
            Write-Info "Removendo servico via sc.exe..."
            & sc.exe delete Duplicati | Out-Null
            Start-Sleep -Seconds 2
        }
    }

    # 2. Desinstalar pacotes MSI registrados no Windows
    $regEntries = Find-DuplicatiRegistryEntries
    foreach ($entry in $regEntries) {
        $productCode = $entry.PSChildName
        Write-Info "Desinstalando $($entry.DisplayName) ($productCode)..."
        if ($productCode -match '^\{[0-9A-Fa-f-]+\}$') {
            $proc = Start-Process -FilePath "msiexec.exe" -ArgumentList @("/x", $productCode, "/qn", "/norestart") -Wait -PassThru
            Write-Info "msiexec /x concluido (codigo $($proc.ExitCode))."
        } elseif ($entry.UninstallString) {
            if ($entry.UninstallString -match '\{[0-9A-Fa-f-]+\}') {
                $guid = $Matches[0]
                $proc = Start-Process -FilePath "msiexec.exe" -ArgumentList @("/x", $guid, "/qn", "/norestart") -Wait -PassThru
                Write-Info "msiexec /x concluido (codigo $($proc.ExitCode))."
            }
        }
    }

    # 3. Remover pastas residuais da instalacao e do webroot Imp Save
    $dirsToRemove = @(
        "C:\Program Files\Duplicati 2",
        "C:\Program Files (x86)\Duplicati 2",
        $WebrootBase
    ) | Select-Object -Unique

    foreach ($dir in $dirsToRemove) {
        if (Test-Path $dir) {
            Write-Info "Removendo pasta residual: $dir"
            Remove-Item -Path $dir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    # 4. Remover atalho anterior da Area de Trabalho
    $desktopShortcut = Join-Path ([Environment]::GetFolderPath("CommonDesktopDirectory")) "Imp Save.url"
    if (Test-Path $desktopShortcut) {
        Remove-Item -Path $desktopShortcut -Force -ErrorAction SilentlyContinue
    }

    Write-Info "Desinstalacao concluida."
}

Write-Host "==============================================" -ForegroundColor Green
Write-Host "       Instalador Imp Save (Windows)          " -ForegroundColor Green
Write-Host "==============================================" -ForegroundColor Green

# 1. Validar arquivos do frontend compilado (dist/ngclient/browser)
Write-Step "Verificando arquivos da interface Imp Save..."
if (-not (Test-Path (Join-Path $FrontendSource "index.html"))) {
    throw "Build do Imp Save nao encontrado em '$FrontendSource' (index.html ausente). Copie o conteudo de dist/ngclient/browser para '$FrontendSource' antes de executar."
}
if (-not (Test-Path (Join-Path $FrontendSource "assets\brand\imp-logo.svg"))) {
    throw "A pasta '$FrontendSource' nao parece conter o build do Imp Save (assets\brand\imp-logo.svg ausente). Rode 'bash deploy/windows/prepare-package.sh' no WSL."
}
Write-Info "Interface Imp Save validada em: $FrontendSource"

# 2. Localizar MSI na pasta (se nao informado)
if ([string]::IsNullOrWhiteSpace($MsiPath)) {
    $detectedMsi = Get-ChildItem -Path $ScriptDir -Filter "duplicati*.msi" -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
    if ($detectedMsi) {
        $MsiPath = $detectedMsi.FullName
    }
}

# 3. Verificar se ja existe instalacao do Duplicati
Write-Step "Verificando instalacao existente do Duplicati..."
$existingDir = Find-DuplicatiInstallDir
$existingSvc = Get-Service -Name "Duplicati" -ErrorAction SilentlyContinue
$existingReg = Find-DuplicatiRegistryEntries

if ($existingDir -or $existingSvc -or ($existingReg.Count -gt 0)) {
    Write-Host "`nFoi encontrada uma instalacao existente do Duplicati neste computador:" -ForegroundColor Yellow
    if ($existingDir) { Write-Host "  - Pasta: $existingDir" -ForegroundColor Yellow }
    if ($existingSvc) { Write-Host "  - Servico Windows: $($existingSvc.Name) (Status: $($existingSvc.Status))" -ForegroundColor Yellow }
    foreach ($entry in $existingReg) {
        Write-Host "  - Programa instalado: $($entry.DisplayName) $($entry.DisplayVersion)" -ForegroundColor Yellow
    }

    Write-Host "`nEscolha uma opcao:" -ForegroundColor Cyan
    Write-Host "  [1] Desinstalar completamente o Duplicati e continuar com uma instalacao limpa do Imp Save"
    Write-Host "  [2] Encerrar o processo de instalacao"

    $choice = Read-Host "`nDigite 1 ou 2"
    if ($choice -eq "1") {
        if ([string]::IsNullOrWhiteSpace($MsiPath) -or -not (Test-Path $MsiPath)) {
            throw "Para realizar uma instalacao limpa apos desinstalar, coloque o arquivo duplicati*.msi na mesma pasta do script (ou informe -MsiPath)."
        }
        Uninstall-ExistingDuplicati
    } else {
        Write-Host "`nInstalacao encerrada pelo usuario. Nenhuma alteracao foi feita." -ForegroundColor Yellow
        exit 0
    }
} else {
    Write-Info "Nenhuma instalacao anterior do Duplicati encontrada."
}

# 4. Instalar Duplicati via MSI
if ([string]::IsNullOrWhiteSpace($MsiPath) -or -not (Test-Path $MsiPath)) {
    throw "Instalador MSI do Duplicati nao encontrado. Coloque o arquivo duplicati*.msi junto deste script ou informe -MsiPath."
}

Write-Step "Instalando motor Duplicati a partir de $(Split-Path $MsiPath -Leaf)..."
$logFile = Join-Path $env:TEMP "impsave-duplicati-install.log"
$msiArgs = @("/i", "`"$MsiPath`"", "/qn", "/norestart", "/l*v", "`"$logFile`"")
$proc = Start-Process -FilePath "msiexec.exe" -ArgumentList $msiArgs -Wait -PassThru
if ($proc.ExitCode -ne 0 -and $proc.ExitCode -ne 3010) {
    throw "Falha na instalacao do MSI (codigo $($proc.ExitCode)). Verifique o log em: $logFile"
}
Write-Info "Motor Duplicati instalado com sucesso (codigo $($proc.ExitCode))."

# Parar qualquer TrayIcon/servico iniciado automaticamente pelo MSI
Stop-DuplicatiProcessesAndService

# 5. Localizar pasta de instalacao do Duplicati
$duplicatiDir = Find-DuplicatiInstallDir
if (-not $duplicatiDir) {
    throw "Instalacao do Duplicati nao encontrada em 'C:\Program Files\Duplicati 2' apos o MSI."
}
Write-Info "Duplicati localizado em: $duplicatiDir"

# 6. Preparar webroot isolado do Imp Save + substituir ngclient padrao
Write-Step "Instalando interface personalizada Imp Save em $WebrootBase..."
$origWebroot = Join-Path $duplicatiDir "webroot"
$targetNgClient = Join-Path $WebrootBase "ngclient"

New-Item -ItemType Directory -Path $WebrootBase -Force | Out-Null

if (Test-Path $origWebroot) {
    Get-ChildItem -Path $origWebroot -Exclude "ngclient" | ForEach-Object {
        Copy-Item -Path $_.FullName -Destination $WebrootBase -Recurse -Force
    }
}

if (Test-Path $targetNgClient) {
    Remove-Item -Path $targetNgClient -Recurse -Force
}
New-Item -ItemType Directory -Path $targetNgClient -Force | Out-Null
Copy-Item -Path (Join-Path $FrontendSource "*") -Destination $targetNgClient -Recurse -Force
Write-Info "Arquivos do Imp Save copiados para: $targetNgClient"

# Substituir tambem o ngclient padrao da instalacao (garante uso pelo TrayIcon e qualquer atalho)
$installedNgClient = Join-Path $origWebroot "ngclient"
$backupNgClient = Join-Path $origWebroot "ngclient.orig"
if (Test-Path $installedNgClient) {
    if (-not (Test-Path $backupNgClient)) {
        Rename-Item -Path $installedNgClient -NewName "ngclient.orig"
        Write-Info "Backup do ngclient original salvo em: $backupNgClient"
    } else {
        Remove-Item -Path $installedNgClient -Recurse -Force
    }
}
New-Item -ItemType Directory -Path $installedNgClient -Force | Out-Null
Copy-Item -Path (Join-Path $FrontendSource "*") -Destination $installedNgClient -Recurse -Force
Write-Info "Interface padrao em '$installedNgClient' substituida pelo Imp Save."

# Gravar preload.json (UTF-8 sem BOM) na pasta de instalacao
$preloadPath = Join-Path $duplicatiDir "preload.json"
$preloadJson = @"
{
  "args": {
    "*": [
      "--webservice-webroot=$($WebrootBase.Replace('\', '\\'))"
    ]
  }
}
"@
[System.IO.File]::WriteAllText($preloadPath, $preloadJson, (New-Object System.Text.UTF8Encoding($false)))
Write-Info "preload.json configurado em: $preloadPath"

# 7. Configurar e iniciar o servico Windows do Duplicati com --webservice-webroot
if (-not $SkipServiceInstall) {
    Write-Step "Configurando servico Windows com --webservice-webroot..."
    $serviceExe = Join-Path $duplicatiDir "Duplicati.WindowsService.exe"
    if (-not (Test-Path $serviceExe)) {
        throw "Executavel do servico nao encontrado: $serviceExe"
    }

    $existingSvc = Get-Service -Name "Duplicati" -ErrorAction SilentlyContinue
    if ($existingSvc) {
        Write-Info "Reconfigurando servico existente..."
        & $serviceExe uninstall | Out-Null
        Start-Sleep -Seconds 2
    }

    & $serviceExe install "--webservice-webroot=$WebrootBase" "--webservice-port=$Port" "--webservice-interface=loopback"
    if ($LASTEXITCODE -ne 0) {
        throw "Falha ao registrar o servico Duplicati (codigo $LASTEXITCODE)."
    }

    Set-Service -Name "Duplicati" -StartupType Automatic
    Start-Service -Name "Duplicati"
    Start-Sleep -Seconds 3

    $svcCheck = Get-Service -Name "Duplicati" -ErrorAction SilentlyContinue
    if (-not $svcCheck -or $svcCheck.Status -ne "Running") {
        Write-Warn "O servico Duplicati nao permaneceu em execucao (Status: $($svcCheck.Status))."
        Write-Warn "Teste no PowerShell: & `"$duplicatiDir\Duplicati.Server.exe`" --webservice-webroot=`"$WebrootBase`" --webservice-port=$Port"
    } else {
        Write-Info "Servico Duplicati ativo em modo automatico na porta $Port."
    }
}

# 8. Criar atalho "Imp Save" na Area de Trabalho Publica
if (-not $SkipDesktopShortcut) {
    Write-Step "Criando atalho 'Imp Save' na Area de Trabalho..."
    $desktopDir = [Environment]::GetFolderPath("CommonDesktopDirectory")
    $shortcutPath = Join-Path $desktopDir "Imp Save.url"
    $urlContent = @"
[InternetShortcut]
URL=http://localhost:$Port/ngclient/
"@
    Set-Content -Path $shortcutPath -Value $urlContent -Encoding ASCII
    Write-Info "Atalho criado em: $shortcutPath"
}

Write-Host "`n==============================================" -ForegroundColor Green
Write-Host "   Imp Save instalado e pronto para uso!      " -ForegroundColor Green
Write-Host "   Acesse: http://localhost:$Port/ngclient/   " -ForegroundColor Cyan
Write-Host "   Dica: use Ctrl+Shift+R na primeira abertura" -ForegroundColor Yellow
Write-Host "==============================================`n" -ForegroundColor Green
