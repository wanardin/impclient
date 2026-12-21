<#
.SYNOPSIS
    Motor de instalacao e desinstalacao online do Imp Save (usado pelo instalador grafico Inno Setup).
.DESCRIPTION
    - Baixa automaticamente a ultima versao estavel do Duplicati (MSI) do GitHub oficial.
    - Baixa automaticamente a interface compilada do Imp Save (imp-save-ngclient.zip) do GitHub Releases.
    - Instala/atualiza o Duplicati silenciosamente, substitui o ngclient, grava preload.json (UTF-8 sem BOM)
      e configura o servico Windows automatico na porta escolhida.
#>

[CmdletBinding()]
param(
    [ValidateSet("Install", "Uninstall")]
    [string]$Action = "Install",

    [int]$Port = 8200,

    [string]$WebrootBase = "C:\ImpSave\webroot",

    [string]$DataFolder = "C:\ImpSave\data",

    [string]$DuplicatiRepo = "duplicati/duplicati",

    [string]$UiRepo = "wanardin/impclient",

    [string]$UiAssetName = "imp-save-ngclient.zip",

    [string]$PasswordFile = ""
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$LogPath = Join-Path $env:TEMP "ImpSave-Setup.log"

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $line = "[{0}] [{1}] {2}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $Level, $Message
    Add-Content -Path $LogPath -Value $line -Encoding UTF8
    Write-Host $line
}

function Find-DuplicatiInstallDir {
    $candidates = @(
        "C:\Program Files\Duplicati 2",
        "C:\Program Files (x86)\Duplicati 2"
    )
    foreach ($dir in $candidates) {
        if ((Test-Path (Join-Path $dir "Duplicati.Server.exe")) -or (Test-Path (Join-Path $dir "Duplicati.WindowsService.exe"))) {
            return $dir
        }
    }
    return $null
}

function Stop-DuplicatiProcessesAndService {
    $svc = Get-Service -Name "Duplicati" -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -ne "Stopped") {
        Write-Log "Parando servico Duplicati..."
        Stop-Service -Name "Duplicati" -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }

    $procs = Get-Process -Name "Duplicati*" -ErrorAction SilentlyContinue
    if ($procs) {
        Write-Log "Encerrando processos Duplicati em execucao..."
        $procs | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
}

function Get-LatestDuplicatiMsiAsset {
    param([string]$Repo)

    $headers = @{
        "User-Agent" = "ImpSave-Installer/1.0"
        "Accept"     = "application/vnd.github+json"
    }

    $archPattern = if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { "win-arm64-gui\.msi$" } else { "win-x64-gui\.msi$" }

    Write-Log "Consultando ultima versao estavel do Duplicati em github.com/$Repo..."
    $releases = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases?per_page=20" -Headers $headers -TimeoutSec 30

    # Preferencia 1: release nao-prerelease com 'stable' no nome/tag e MSI compativel
    foreach ($rel in $releases) {
        if ($rel.draft -or $rel.prerelease) { continue }
        $asset = $rel.assets | Where-Object { $_.name -match $archPattern } | Select-Object -First 1
        if ($asset -and ($rel.tag_name -match "stable" -or $asset.name -match "stable")) {
            return @{
                Tag         = $rel.tag_name
                FileName    = $asset.name
                DownloadUrl = $asset.browser_download_url
            }
        }
    }

    # Preferencia 2: qualquer release nao-prerelease com MSI compativel
    foreach ($rel in $releases) {
        if ($rel.draft -or $rel.prerelease) { continue }
        $asset = $rel.assets | Where-Object { $_.name -match $archPattern } | Select-Object -First 1
        if ($asset) {
            return @{
                Tag         = $rel.tag_name
                FileName    = $asset.name
                DownloadUrl = $asset.browser_download_url
            }
        }
    }

    throw "Nao foi possivel localizar o instalador MSI ($archPattern) nas releases de github.com/$Repo."
}

function Invoke-FileDownload {
    param(
        [string]$Url,
        [string]$Destination,
        [string]$Label
    )

    Write-Log "Baixando $Label de: $Url"
    $headers = @{ "User-Agent" = "ImpSave-Installer/1.0" }
    Invoke-WebRequest -Uri $Url -OutFile $Destination -Headers $headers -UseBasicParsing -TimeoutSec 600
    if (-not (Test-Path $Destination) -or ((Get-Item $Destination).Length -lt 1024)) {
        throw "Download invalido ou vazio para $Label ($Url)."
    }
    $sizeMB = [math]::Round(((Get-Item $Destination).Length / 1MB), 2)
    Write-Log "$Label baixado com sucesso ($sizeMB MB)."
}

function ConvertTo-Win32Arg {
    param([string]$Value)
    $escaped = $Value -replace '(\\*)"', '$1$1\"'
    $escaped = $escaped -replace '(\\+)$', '$1$1'
    return '"' + $escaped + '"'
}

function Test-DuplicatiLogin {
    param(
        [int]$Port,
        [string]$Password,
        [int]$TimeoutSeconds = 25
    )

    $body = (@{ Password = $Password; RememberMe = $false } | ConvertTo-Json -Compress)
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)

    while ((Get-Date) -lt $deadline) {
        try {
            $resp = Invoke-WebRequest -Uri "http://127.0.0.1:$Port/api/v1/auth/login" `
                -Method Post `
                -ContentType "application/json" `
                -Body $body `
                -UseBasicParsing `
                -TimeoutSec 5
            if ($resp.StatusCode -eq 200) {
                return $true
            }
        }
        catch {
            Start-Sleep -Milliseconds 700
        }
    }
    return $false
}

function Set-DuplicatiServicePassword {
    param(
        [string]$DuplicatiDir,
        [string]$DataFolder,
        [string]$Password,
        [int]$Port
    )

    if ([string]::IsNullOrEmpty($Password)) {
        return
    }

    $serverExe = Join-Path $DuplicatiDir "Duplicati.Server.exe"
    if (-not (Test-Path $serverExe)) {
        throw "Executavel Duplicati.Server.exe nao encontrado em: $DuplicatiDir"
    }

    New-Item -ItemType Directory -Path $DataFolder -Force | Out-Null

    Write-Log "Configurando senha de acesso do servico Imp Save em: $DataFolder"
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $serverExe
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.Arguments = @(
        (ConvertTo-Win32Arg "--server-datafolder=$DataFolder"),
        (ConvertTo-Win32Arg "--webservice-password=$Password"),
        "--webservice-reset-jwt-config",
        "--webservice-port=$Port",
        "--webservice-interface=loopback"
    ) -join " "

    $proc = [System.Diagnostics.Process]::Start($psi)
    $loginOk = $false
    try {
        $loginOk = Test-DuplicatiLogin -Port $Port -Password $Password -TimeoutSeconds 30
    }
    finally {
        if ($proc -and -not $proc.HasExited) {
            $proc.Kill()
            $proc.WaitForExit(5000) | Out-Null
        }
    }
    Start-Sleep -Seconds 2

    if (-not $loginOk) {
        throw "Nao foi possivel validar a gravacao da senha no banco do Imp Save ($DataFolder)."
    }
    Write-Log "Senha de acesso gravada e validada com sucesso em: $DataFolder"
}

function Install-ImpSave {
    Write-Log "=== Iniciando instalacao online do Imp Save (Porta: $Port) ==="
    $workDir = Join-Path $env:TEMP ("ImpSaveSetup-" + [Guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $workDir -Force | Out-Null

    $resolvedPassword = ""
    if (-not [string]::IsNullOrWhiteSpace($PasswordFile) -and (Test-Path $PasswordFile)) {
        $resolvedPassword = [System.IO.File]::ReadAllText($PasswordFile, [System.Text.Encoding]::UTF8)
        Remove-Item -Path $PasswordFile -Force -ErrorAction SilentlyContinue
    }

    try {
        # 1. Resolver e baixar ultima versao do Duplicati
        $dupAsset = Get-LatestDuplicatiMsiAsset -Repo $DuplicatiRepo
        Write-Log "Versao selecionada do Duplicati: $($dupAsset.Tag) ($($dupAsset.FileName))"
        $msiPath = Join-Path $workDir $dupAsset.FileName
        Invoke-FileDownload -Url $dupAsset.DownloadUrl -Destination $msiPath -Label "Duplicati ($($dupAsset.Tag))"

        # 2. Baixar interface Imp Save do GitHub Releases
        $uiUrl = "https://github.com/$UiRepo/releases/latest/download/$UiAssetName"
        $uiZipPath = Join-Path $workDir $UiAssetName
        Invoke-FileDownload -Url $uiUrl -Destination $uiZipPath -Label "Interface Imp Save ($UiAssetName)"

        # 3. Extrair e validar interface Imp Save antes de tocar na instalacao
        $uiExtractDir = Join-Path $workDir "ngclient"
        Write-Log "Extraindo interface Imp Save..."
        Expand-Archive -Path $uiZipPath -DestinationPath $uiExtractDir -Force

        # Suportar zip com pasta raiz 'ngclient' ou 'browser' ou arquivos direto na raiz
        if (-not (Test-Path (Join-Path $uiExtractDir "index.html"))) {
            if (Test-Path (Join-Path $uiExtractDir "browser\index.html")) {
                $uiExtractDir = Join-Path $uiExtractDir "browser"
            } elseif (Test-Path (Join-Path $uiExtractDir "ngclient\index.html")) {
                $uiExtractDir = Join-Path $uiExtractDir "ngclient"
            }
        }
        if (-not (Test-Path (Join-Path $uiExtractDir "index.html"))) {
            throw "O pacote $UiAssetName nao contem index.html valido."
        }
        Write-Log "Interface Imp Save validada em: $uiExtractDir"

        # 4. Parar instalacao existente (se houver) e instalar/atualizar MSI do Duplicati
        Stop-DuplicatiProcessesAndService

        $msiLog = Join-Path $env:TEMP "ImpSave-Duplicati-MSI.log"
        Write-Log "Instalando motor Duplicati silenciosamente..."
        $proc = Start-Process -FilePath "msiexec.exe" `
            -ArgumentList @("/i", "`"$msiPath`"", "/qn", "/norestart", "/l*v", "`"$msiLog`"") `
            -Wait -PassThru

        if ($proc.ExitCode -ne 0 -and $proc.ExitCode -ne 3010) {
            throw "Falha ao instalar o MSI do Duplicati (codigo $($proc.ExitCode)). Log: $msiLog"
        }
        Write-Log "Duplicati instalado com sucesso (codigo $($proc.ExitCode))."

        Stop-DuplicatiProcessesAndService

        $duplicatiDir = Find-DuplicatiInstallDir
        if (-not $duplicatiDir) {
            throw "Pasta de instalacao do Duplicati nao encontrada apos o MSI."
        }
        Write-Log "Duplicati localizado em: $duplicatiDir"

        # 5. Montar webroot isolado em C:\ImpSave\webroot
        $origWebroot = Join-Path $duplicatiDir "webroot"
        $targetNgClient = Join-Path $WebrootBase "ngclient"

        New-Item -ItemType Directory -Path $WebrootBase -Force | Out-Null
        if (Test-Path $origWebroot) {
            Get-ChildItem -Path $origWebroot -Exclude "ngclient", "ngclient.orig" | ForEach-Object {
                Copy-Item -Path $_.FullName -Destination $WebrootBase -Recurse -Force
            }
        }
        if (Test-Path $targetNgClient) {
            Remove-Item -Path $targetNgClient -Recurse -Force
        }
        New-Item -ItemType Directory -Path $targetNgClient -Force | Out-Null
        Copy-Item -Path (Join-Path $uiExtractDir "*") -Destination $targetNgClient -Recurse -Force
        Write-Log "Webroot isolado configurado em: $targetNgClient"

        # 6. Substituir tambem o ngclient padrao da instalacao (preservando ngclient.orig)
        $installedNgClient = Join-Path $origWebroot "ngclient"
        $backupNgClient = Join-Path $origWebroot "ngclient.orig"
        if (Test-Path $installedNgClient) {
            if (-not (Test-Path $backupNgClient)) {
                Rename-Item -Path $installedNgClient -NewName "ngclient.orig"
            } else {
                Remove-Item -Path $installedNgClient -Recurse -Force
            }
        }
        New-Item -ItemType Directory -Path $installedNgClient -Force | Out-Null
        Copy-Item -Path (Join-Path $uiExtractDir "*") -Destination $installedNgClient -Recurse -Force
        Write-Log "Interface padrao substituida em: $installedNgClient"

        # 7. Gravar preload.json (UTF-8 sem BOM) apontando para o webroot e datafolder do Imp Save
        $preloadPath = Join-Path $duplicatiDir "preload.json"
        $preloadJson = @"
{
  "args": {
    "*": [
      "--webservice-webroot=$($WebrootBase.Replace('\', '\\'))",
      "--server-datafolder=$($DataFolder.Replace('\', '\\'))"
    ]
  }
}
"@
        [System.IO.File]::WriteAllText($preloadPath, $preloadJson, (New-Object System.Text.UTF8Encoding($false)))
        Write-Log "preload.json gravado em: $preloadPath"

        # 8. Configurar senha de acesso (se informada no assistente)
        if (-not [string]::IsNullOrEmpty($resolvedPassword)) {
            Set-DuplicatiServicePassword -DuplicatiDir $duplicatiDir -DataFolder $DataFolder -Password $resolvedPassword -Port $Port
        }

        # 9. Configurar e iniciar servico Windows Duplicati
        $serviceExe = Join-Path $duplicatiDir "Duplicati.WindowsService.exe"
        if (-not (Test-Path $serviceExe)) {
            throw "Executavel do servico nao encontrado: $serviceExe"
        }

        $existingSvc = Get-Service -Name "Duplicati" -ErrorAction SilentlyContinue
        if ($existingSvc) {
            Write-Log "Reconfigurando servico Windows Duplicati..."
            & $serviceExe uninstall | Out-Null
            Start-Sleep -Seconds 2
        }

        & $serviceExe install "--server-datafolder=$DataFolder" "--webservice-webroot=$WebrootBase" "--webservice-port=$Port" "--webservice-interface=loopback"
        if ($LASTEXITCODE -ne 0) {
            throw "Falha ao registrar o servico Duplicati (codigo $LASTEXITCODE)."
        }

        Set-Service -Name "Duplicati" -StartupType Automatic
        Start-Service -Name "Duplicati"
        Start-Sleep -Seconds 3

        $svcCheck = Get-Service -Name "Duplicati" -ErrorAction SilentlyContinue
        if (-not $svcCheck -or $svcCheck.Status -ne "Running") {
            throw "O servico Duplicati nao permaneceu em execucao (Status: $($svcCheck.Status))."
        }

        if (-not [string]::IsNullOrEmpty($resolvedPassword)) {
            if (-not (Test-DuplicatiLogin -Port $Port -Password $resolvedPassword -TimeoutSeconds 25)) {
                throw "O servico iniciou na porta $Port, mas nao aceitou a senha configurada."
            }
            Write-Log "Autenticacao no servico Duplicati validada com sucesso na porta $Port."
        }
        Write-Log "Servico Duplicati ativo na porta $Port."
        Write-Log "=== Instalacao concluida com sucesso! ==="
    }
    finally {
        if (Test-Path $workDir) {
            Remove-Item -Path $workDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

function Uninstall-ImpSave {
    Write-Log "=== Iniciando desinstalacao do Imp Save ==="
    Stop-DuplicatiProcessesAndService

    $duplicatiDir = Find-DuplicatiInstallDir
    if ($duplicatiDir) {
        $serviceExe = Join-Path $duplicatiDir "Duplicati.WindowsService.exe"
        $svc = Get-Service -Name "Duplicati" -ErrorAction SilentlyContinue
        if ($svc -and (Test-Path $serviceExe)) {
            Write-Log "Removendo servico Windows Duplicati..."
            & $serviceExe uninstall | Out-Null
            Start-Sleep -Seconds 2
        }

        $preloadPath = Join-Path $duplicatiDir "preload.json"
        if (Test-Path $preloadPath) {
            Remove-Item -Path $preloadPath -Force -ErrorAction SilentlyContinue
        }
    }

    # Desinstalar MSI do Duplicati se presente no registro
    $regRoots = @(
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    foreach ($root in $regRoots) {
        $items = Get-ItemProperty -Path $root -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like "*Duplicati*" }
        foreach ($item in $items) {
            $guidMatch = [regex]::Match($item.UninstallString, '\{[0-9A-Fa-f\-]+\}')
            if ($guidMatch.Success) {
                Write-Log "Desinstalando $($item.DisplayName) ($($guidMatch.Value))..."
                Start-Process -FilePath "msiexec.exe" -ArgumentList @("/x", $guidMatch.Value, "/qn", "/norestart") -Wait
            }
        }
    }

    if (Test-Path $WebrootBase) {
        Write-Log "Removendo webroot em $WebrootBase..."
        Remove-Item -Path $WebrootBase -Recurse -Force -ErrorAction SilentlyContinue
    }

    Write-Log "=== Desinstalacao concluida ==="
}

try {
    if ($Action -eq "Install") {
        Install-ImpSave
    } else {
        Uninstall-ImpSave
    }
    exit 0
}
catch {
    Write-Log "ERRO: $($_.Exception.Message)" "ERROR"
    exit 1
}
