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
function RtlGenRandom(var Buffer: Byte; Length: LongWord): Boolean;
  external 'SystemFunction036@advapi32.dll stdcall';

var
  PortPage: TInputQueryWizardPage;
  PasswordPage: TWizardPage;
  PasswordEdit: TPasswordEdit;
  ConfirmEdit: TPasswordEdit;
  ShowPasswordCheck: TNewCheckBox;
  GenerateBtn: TNewButton;
  CopyBtn: TNewButton;
  CopyStatusLabel: TNewStaticText;
  ClipboardHelper: TNewEdit;
  SelectedPort: String;
  SelectedPassword: String;
  InstallSucceeded: Boolean;

function GetRandomByte: Byte;
var
  B: Byte;
begin
  B := 0;
  if not RtlGenRandom(B, 1) then
    B := 0;
  Result := B;
end;

function GetRandomIndex(MaxExclusive: Integer): Integer;
var
  Limit, B: Integer;
begin
  if MaxExclusive <= 1 then
  begin
    Result := 0;
    Exit;
  end;
  Limit := 256 - (256 mod MaxExclusive);
  repeat
    B := GetRandomByte;
  until B < Limit;
  Result := B mod MaxExclusive;
end;

function GenerateStrongPassword(LengthTarget: Integer): String;
var
  LowerChars, UpperChars, DigitChars, SpecialChars, AllChars: String;
  Pwd: String;
  I, J: Integer;
  TempCh: Char;
begin
  LowerChars := 'abcdefghijklmnopqrstuvwxyz';
  UpperChars := 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  DigitChars := '0123456789';
  SpecialChars := '!@#$%&*()-_=+[]?';
  AllChars := LowerChars + UpperChars + DigitChars + SpecialChars;

  if LengthTarget < 12 then
    LengthTarget := 16;

  // Garantir pelo menos 1 caractere de cada categoria obrigatoria
  Pwd :=
    LowerChars[GetRandomIndex(Length(LowerChars)) + 1] +
    UpperChars[GetRandomIndex(Length(UpperChars)) + 1] +
    DigitChars[GetRandomIndex(Length(DigitChars)) + 1] +
    SpecialChars[GetRandomIndex(Length(SpecialChars)) + 1];

  while Length(Pwd) < LengthTarget do
    Pwd := Pwd + AllChars[GetRandomIndex(Length(AllChars)) + 1];

  // Embaralhar (Fisher-Yates)
  for I := Length(Pwd) downto 2 do
  begin
    J := GetRandomIndex(I) + 1;
    TempCh := Pwd[I];
    Pwd[I] := Pwd[J];
    Pwd[J] := TempCh;
  end;

  Result := Pwd;
end;

function ValidatePasswordStrength(const Pwd: String; var ErrorMsg: String): Boolean;
var
  I: Integer;
  Ch: Char;
  HasLower, HasUpper, HasDigit, HasSpecial: Boolean;
begin
  HasLower := False;
  HasUpper := False;
  HasDigit := False;
  HasSpecial := False;

  for I := 1 to Length(Pwd) do
  begin
    Ch := Pwd[I];
    if (Ch >= 'a') and (Ch <= 'z') then
      HasLower := True
    else if (Ch >= 'A') and (Ch <= 'Z') then
      HasUpper := True
    else if (Ch >= '0') and (Ch <= '9') then
      HasDigit := True
    else if (Ord(Ch) >= 33) and (Ord(Ch) <= 126) then
      HasSpecial := True;
  end;

  ErrorMsg := '';
  if Length(Pwd) < 12 then
    ErrorMsg := ErrorMsg + '- Minimo de 12 caracteres' + #13#10;
  if not HasLower then
    ErrorMsg := ErrorMsg + '- Pelo menos uma letra minuscula (a-z)' + #13#10;
  if not HasUpper then
    ErrorMsg := ErrorMsg + '- Pelo menos uma letra maiuscula (A-Z)' + #13#10;
  if not HasDigit then
    ErrorMsg := ErrorMsg + '- Pelo menos um numero (0-9)' + #13#10;
  if not HasSpecial then
    ErrorMsg := ErrorMsg + '- Pelo menos um caractere especial (ex.: !@#$%&*)' + #13#10;

  Result := (ErrorMsg = '');
end;

procedure ToggleShowPassword(Sender: TObject);
begin
  if ShowPasswordCheck.Checked then
  begin
    PasswordEdit.PasswordChar := #0;
    ConfirmEdit.PasswordChar := #0;
  end
  else
  begin
    PasswordEdit.PasswordChar := '*';
    ConfirmEdit.PasswordChar := '*';
  end;
end;

procedure OnGeneratePasswordClick(Sender: TObject);
var
  NewPwd: String;
begin
  NewPwd := GenerateStrongPassword(16);
  PasswordEdit.Text := NewPwd;
  ConfirmEdit.Text := NewPwd;
  ShowPasswordCheck.Checked := True;
  ToggleShowPassword(nil);
  CopyStatusLabel.Caption := 'Senha forte gerada (16 caracteres). Clique em "Copiar senha" para guarda-la.';
end;

procedure OnCopyPasswordClick(Sender: TObject);
begin
  if Trim(PasswordEdit.Text) = '' then
  begin
    CopyStatusLabel.Caption := 'Digite ou gere uma senha antes de copiar.';
    Exit;
  end;

  ClipboardHelper.Text := PasswordEdit.Text;
  ClipboardHelper.SelectAll;
  SendMessage(ClipboardHelper.Handle, $0301, 0, 0); // WM_COPY
  ClipboardHelper.Text := '';
  CopyStatusLabel.Caption := 'Senha copiada para a area de transferencia (Ctrl+V para colar).';
end;

procedure InitializeWizard;
var
  DescLabel, PwdLabel, ConfirmLabel: TNewStaticText;
  TopPos: Integer;
begin
  SelectedPort := '8200';
  SelectedPassword := '';
  InstallSucceeded := False;

  PortPage := CreateInputQueryPage(
    wpWelcome,
    'Configuracao de Acesso do Imp Save',
    'Defina a porta local em que o servico do Imp Save sera executado.',
    'Durante a instalacao, o assistente baixara automaticamente a versao estavel mais recente do motor Duplicati e a interface personalizada do Imp Save no GitHub.'
  );
  PortPage.Add('Porta HTTP local (padrao: 8200):', False);
  PortPage.Values[0] := SelectedPort;

  PasswordPage := CreateCustomPage(
    PortPage.ID,
    'Senha de Acesso do Imp Save',
    'Crie uma senha forte para proteger o acesso ao painel do Imp Save.'
  );

  TopPos := 0;

  DescLabel := TNewStaticText.Create(PasswordPage);
  DescLabel.Parent := PasswordPage.Surface;
  DescLabel.Left := 0;
  DescLabel.Top := TopPos;
  DescLabel.Width := PasswordPage.SurfaceWidth;
  DescLabel.AutoSize := True;
  DescLabel.WordWrap := True;
  DescLabel.Caption :=
    'Preenchimento obrigatorio. A senha deve ter no minimo 12 caracteres, incluindo letras minusculas, letras maiusculas, numeros e caracteres especiais.';
  TopPos := DescLabel.Top + DescLabel.Height + ScaleY(14);

  PwdLabel := TNewStaticText.Create(PasswordPage);
  PwdLabel.Parent := PasswordPage.Surface;
  PwdLabel.Left := 0;
  PwdLabel.Top := TopPos;
  PwdLabel.Caption := 'Senha de acesso (*):';
  TopPos := PwdLabel.Top + PwdLabel.Height + ScaleY(4);

  PasswordEdit := TPasswordEdit.Create(PasswordPage);
  PasswordEdit.Parent := PasswordPage.Surface;
  PasswordEdit.Left := 0;
  PasswordEdit.Top := TopPos;
  PasswordEdit.Width := PasswordPage.SurfaceWidth;
  PasswordEdit.PasswordChar := '*';
  TopPos := PasswordEdit.Top + PasswordEdit.Height + ScaleY(10);

  ConfirmLabel := TNewStaticText.Create(PasswordPage);
  ConfirmLabel.Parent := PasswordPage.Surface;
  ConfirmLabel.Left := 0;
  ConfirmLabel.Top := TopPos;
  ConfirmLabel.Caption := 'Confirmar senha (*):';
  TopPos := ConfirmLabel.Top + ConfirmLabel.Height + ScaleY(4);

  ConfirmEdit := TPasswordEdit.Create(PasswordPage);
  ConfirmEdit.Parent := PasswordPage.Surface;
  ConfirmEdit.Left := 0;
  ConfirmEdit.Top := TopPos;
  ConfirmEdit.Width := PasswordPage.SurfaceWidth;
  ConfirmEdit.PasswordChar := '*';
  TopPos := ConfirmEdit.Top + ConfirmEdit.Height + ScaleY(10);

  ShowPasswordCheck := TNewCheckBox.Create(PasswordPage);
  ShowPasswordCheck.Parent := PasswordPage.Surface;
  ShowPasswordCheck.Left := 0;
  ShowPasswordCheck.Top := TopPos;
  ShowPasswordCheck.Width := ScaleX(180);
  ShowPasswordCheck.Caption := 'Mostrar senha';
  ShowPasswordCheck.OnClick := @ToggleShowPassword;
  TopPos := ShowPasswordCheck.Top + ShowPasswordCheck.Height + ScaleY(12);

  GenerateBtn := TNewButton.Create(PasswordPage);
  GenerateBtn.Parent := PasswordPage.Surface;
  GenerateBtn.Left := 0;
  GenerateBtn.Top := TopPos;
  GenerateBtn.Width := ScaleX(150);
  GenerateBtn.Height := ScaleY(26);
  GenerateBtn.Caption := 'Gerar senha forte';
  GenerateBtn.OnClick := @OnGeneratePasswordClick;

  CopyBtn := TNewButton.Create(PasswordPage);
  CopyBtn.Parent := PasswordPage.Surface;
  CopyBtn.Left := GenerateBtn.Left + GenerateBtn.Width + ScaleX(10);
  CopyBtn.Top := TopPos;
  CopyBtn.Width := ScaleX(140);
  CopyBtn.Height := ScaleY(26);
  CopyBtn.Caption := 'Copiar senha (Ctrl+C)';
  CopyBtn.OnClick := @OnCopyPasswordClick;
  TopPos := GenerateBtn.Top + GenerateBtn.Height + ScaleY(10);

  CopyStatusLabel := TNewStaticText.Create(PasswordPage);
  CopyStatusLabel.Parent := PasswordPage.Surface;
  CopyStatusLabel.Left := 0;
  CopyStatusLabel.Top := TopPos;
  CopyStatusLabel.Width := PasswordPage.SurfaceWidth;
  CopyStatusLabel.AutoSize := True;
  CopyStatusLabel.WordWrap := True;
  CopyStatusLabel.Caption := '';

  // Campo auxiliar fora da area visivel para copia Unicode segura para a area de transferencia
  ClipboardHelper := TNewEdit.Create(PasswordPage);
  ClipboardHelper.Parent := PasswordPage.Surface;
  ClipboardHelper.Left := -2000;
  ClipboardHelper.Top := -2000;
  ClipboardHelper.Width := 10;
  ClipboardHelper.Height := 10;
  ClipboardHelper.TabStop := False;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  PortNum: Integer;
  Pwd, ConfirmPwd, ValidationErrors: String;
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
  end
  else if CurPageID = PasswordPage.ID then
  begin
    Pwd := PasswordEdit.Text;
    ConfirmPwd := ConfirmEdit.Text;

    if (Pwd = '') or (ConfirmPwd = '') then
    begin
      MsgBox('Os campos de senha e confirmacao sao obrigatorios.', mbError, MB_OK);
      Result := False;
      Exit;
    end;

    if Pwd <> ConfirmPwd then
    begin
      MsgBox('As senhas informadas nao coincidem. Verifique e tente novamente.', mbError, MB_OK);
      Result := False;
      Exit;
    end;

    if not ValidatePasswordStrength(Pwd, ValidationErrors) then
    begin
      MsgBox(
        'A senha informada nao atende aos requisitos de seguranca:' + #13#10 + #13#10 + ValidationErrors,
        mbError,
        MB_OK
      );
      Result := False;
      Exit;
    end;

    SelectedPassword := Pwd;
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
  PasswordFile: String;
  ResultCode: Integer;
  LogFile: String;
begin
  if CurStep = ssPostInstall then
  begin
    WizardForm.StatusLabel.Caption := 'Baixando ultima versao do Duplicati e da interface Imp Save (pode levar alguns minutos)...';
    WizardForm.ProgressGauge.Style := npbstMarquee;
    PasswordFile := ExpandConstant('{tmp}\impsave-pwd.txt');
    try
      Params :=
        '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\installer-actions.ps1') + '"' +
        ' -Action Install' +
        ' -Port ' + GetPort('') +
        ' -WebrootBase "' + ExpandConstant('{app}\webroot') + '"' +
        ' -UiRepo "{#UiRepo}"' +
        ' -UiAssetName "{#UiAssetName}"';

      if SelectedPassword <> '' then
      begin
        SaveStringToFile(PasswordFile, SelectedPassword, False);
        Params := Params + ' -PasswordFile "' + PasswordFile + '"';
      end;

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
      if FileExists(PasswordFile) then
        DeleteFile(PasswordFile);
      WizardForm.ProgressGauge.Style := npbstNormal;
    end;
  end;
end;
