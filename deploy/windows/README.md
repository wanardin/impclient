# Instalador Windows — Imp Save

Esta pasta contém os scripts para instalar o motor do **Duplicati** no Windows e ativar automaticamente a interface personalizada **Imp Save** em um diretório isolado (`C:\ImpSave\webroot`), preservando sua marca mesmo após atualizações do motor.

## Como montar o pacote (no WSL / Ubuntu)

1. Gere o build de produção e copie automaticamente para `deploy/windows/ngclient`:
   ```bash
   bash deploy/windows/prepare-package.sh
   ```
2. Baixe o instalador oficial `.msi` do Duplicati (ex.: `duplicati-2.4.x.x-win-x64-gui.msi`) e coloque-o dentro da pasta `deploy/windows/`.

A pasta `deploy/windows/` ficará com:
```text
deploy/windows/
├── instalar-impsave.bat       # Duplo clique para instalar (eleva UAC automaticamente)
├── install-impsave.ps1        # Script PowerShell principal
├── duplicati-x.x.x.msi        # Instalador oficial do Duplicati (opcional se já instalado)
└── ngclient/                  # Build compilado do Imp Save (gerado por prepare-package.sh)
```

## Como instalar no Windows

* **Modo simples:** copie a pasta `deploy/windows/` para a máquina Windows e dê duplo clique em **`instalar-impsave.bat`**.
* **Modo avançado (PowerShell como Administrador):**
  ```powershell
  .\install-impsave.ps1 -MsiPath ".\duplicati-2.4.1.1.msi" -Port 8200
  ```
* **Apenas atualizar a interface Imp Save em uma máquina que já tem o Duplicati:** basta executar `instalar-impsave.bat` sem o arquivo `.msi` na pasta.
