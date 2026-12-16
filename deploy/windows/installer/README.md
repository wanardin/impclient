# Instalador Gráfico Online — Imp Save (Inno Setup 6)

Este diretório contém o projeto do instalador gráfico **ImpSave-Setup.exe** para Windows.

## O que o instalador faz automaticamente
1. Exibe um assistente gráfico em Português (*Avançar → Configurar porta → Instalar → Concluir*) com o ícone do **Imp Save**.
2. Consulta o GitHub oficial (`duplicati/duplicati`) e baixa a **última versão estável** do motor Duplicati (`.msi` x64/ARM64).
3. Baixa a versão mais recente da interface compilada **Imp Save** (`imp-save-ngclient.zip`) em `https://github.com/wanardin/impclient/releases/latest/download/imp-save-ngclient.zip`.
4. Instala/atualiza o Duplicati silenciosamente, substitui a interface padrão, cria `C:\ImpSave\webroot\ngclient` e grava `preload.json` (UTF-8 sem BOM).
5. Registra e inicia o **Serviço do Windows (`Duplicati`)** em modo automático apontando para a interface do Imp Save na porta escolhida (padrão `8200`).
6. Cria atalhos no Menu Iniciar e Área de Trabalho e oferece a opção de abrir `http://localhost:<porta>/ngclient/` ao concluir.
7. Registra o desinstalador oficial em *Adicionar ou remover programas* (que remove o serviço, o Duplicati e o webroot).

## Como gerar o `ImpSave-Setup.exe`

### Opção 1 — Automático no GitHub Actions (Recomendado)
O workflow [release-impsave-ui.yml](../../../.github/workflows/release-impsave-ui.yml) é disparado a cada push em `brand/main`, criação de tag `v*` ou manualmente na aba **Actions** do GitHub. Ele:
- Compila a interface (`bun run build:prod`) e empacota `imp-save-ngclient.zip`.
- Compila `ImpSave-Setup.exe` usando Inno Setup 6 em um runner Windows.
- Publica ambos os arquivos automaticamente em **GitHub Releases (`latest`)**.

> **Importante:** Para o instalador baixar `imp-save-ngclient.zip` sem exigir token, o repositório `wanardin/impclient` precisa estar **público** e já ter ao menos 1 release publicada com o asset `imp-save-ngclient.zip`.

### Opção 2 — Compilar localmente no Windows
1. Instale o **Inno Setup 6** (https://jrsoftware.org/isdl.php).
2. Execute `build-installer.bat`.
3. O instalador será gerado em `deploy/windows/installer/output/ImpSave-Setup.exe`.

## Logs de diagnóstico no Windows
Durante a instalação ou desinstalação, os logs completos são salvos em:
- `%TEMP%\ImpSave-Setup.log`
- `%TEMP%\ImpSave-Duplicati-MSI.log`
