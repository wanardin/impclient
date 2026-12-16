; =============================================================================
; Instalador Grafico do Imp Save (Inno Setup 6)
; Baixa automaticamente a ultima versao estavel do Duplicati + interface Imp Save
; no GitHub e configura o Servico Windows com a interface Imp Save por padrao.
; =============================================================================

#define MyAppName "Imp Save"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "Imp Save"
#define MyAppURL "https://github.com/wanardin/impclient"
#define UiRepo "wanardin/impclient"
#define UiAssetName "imp-save-ngclient.zip"

[Setup]
AppId={{8F6D7C3E-4A2B-4B91-9D31-6C5B2E94A10F}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}
DefaultDirName=C:\ImpSave
DisableDirPage=yes
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
OutputDir=output
OutputBaseFilename=ImpSave-Setup
SetupIconFile=imp-save.ico
UninstallDisplayIcon={app}\imp-save.ico
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "desktopicon"; Description: "Criar atalho do Imp Save na &Area de Trabalho"; GroupDescription: "Atalhos:"

[Files]
Source: "installer-actions.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "imp-save.ico"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "http://localhost:{code:GetPort}/ngclient/"; IconFilename: "{app}\imp-save.ico"
Name: "{autodesktop}\{#MyAppName}"; Filename: "http://localhost:{code:GetPort}/ngclient/"; IconFilename: "{app}\imp-save.ico"; Tasks: desktopicon

[Run]
Filename: "http://localhost:{code:GetPort}/ngclient/"; \
  Description: "Abrir o {#MyAppName} no navegador agora"; \
  Flags: shellexec postinstall skipifsilent nowait; \
  Check: WasInstallSuccessful

[UninstallRun]
Filename: "powershell.exe"; \
  Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\installer-actions.ps1"" -Action Uninstall -WebrootBase ""{app}\webroot"""; \
  RunOnceId: "ImpSaveUninstallEngine"; \
  Flags: runhidden waituntilterminated

[Code]
var
  PortPage: TInputQueryWizardPage;
  SelectedPort: String;
  InstallSucceeded: Boolean;

procedure InitializeWizard;
begin
  SelectedPort := '8200';
  InstallSucceeded := False;
  PortPage := CreateInputQueryPage(
    wpWelcome,
    'Configuracao de Acesso do Imp Save',
    'Defina a porta local em que o servico do Imp Save sera executado.',
    'Durante a instalacao, o assistente baixara automaticamente a versao estavel mais recente do motor Duplicati e a interface personalizada do Imp Save no GitHub.'
  );
  PortPage.Add('Porta HTTP local (padrao: 8200):', False);
  PortPage.Values[0] := SelectedPort;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  PortNum: Integer;
begin
  Result := True;
  if CurPageID = PortPage.ID then
  begin
    PortNum := StrToIntDef(Trim(PortPage.Values[0]), -1);
    if (PortNum < 1) or (PortNum > 65535) then
    begin
      MsgBox('Informe um numero de porta valido entre 1 e 65535 (padrao: 8200).', mbError, MB_OK);
      Result := False;
      Exit;
    end;
    SelectedPort := IntToStr(PortNum);
  end;
end;

function GetPort(Param: String): String;
begin
  if SelectedPort = '' then
    Result := '8200'
  else
    Result := SelectedPort;
end;

function WasInstallSuccessful: Boolean;
begin
  Result := InstallSucceeded;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Params: String;
  ResultCode: Integer;
  LogFile: String;
begin
  if CurStep = ssPostInstall then
  begin
    WizardForm.StatusLabel.Caption := 'Baixando ultima versao do Duplicati e da interface Imp Save (pode levar alguns minutos)...';
    WizardForm.ProgressGauge.Style := npbstMarquee;
    try
      Params :=
        '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\installer-actions.ps1') + '"' +
        ' -Action Install' +
        ' -Port ' + GetPort('') +
        ' -WebrootBase "' + ExpandConstant('{app}\webroot') + '"' +
        ' -UiRepo "{#UiRepo}"' +
        ' -UiAssetName "{#UiAssetName}"';

      if Exec('powershell.exe', Params, '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0) then
      begin
        InstallSucceeded := True;
      end
      else
      begin
        InstallSucceeded := False;
        LogFile := ExpandConstant('{%TEMP}\ImpSave-Setup.log');
        MsgBox(
          'Ocorreu um erro ao baixar ou configurar o Imp Save (codigo ' + IntToStr(ResultCode) + ').' + #13#10 + #13#10 +
          'Verifique a conexao com a internet e consulte o log em:' + #13#10 + LogFile,
          mbError,
          MB_OK
        );
      end;
    finally
      WizardForm.ProgressGauge.Style := npbstNormal;
    end;
  end;
end;
