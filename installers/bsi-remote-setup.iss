; BSI Remote — instalador Windows (Inno Setup 6.3+)
;
; O Setup é um "bootstrapper": extrai o aplicativo do Cliente para uma pasta
; temporária e executa a instalação NATIVA do RustDesk (--silent-install), que
; cria a pasta em Arquivos de Programas, o serviço do Windows, os atalhos e a
; entrada em "Aplicativos instalados" (desinstalação completa por lá).
; Assim não há duas instalações/desinstaladores concorrentes.
;
; Compilar (o workflow faz isso):
;   ISCC /DAppVersion=1.0.0 /DSourceDir=..\dist\app /DOutputDir=..\out ^
;        /DBrandingDir=..\branding\out bsi-remote-setup.iss

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\dist\app"
#endif
#ifndef OutputDir
  #define OutputDir "..\out"
#endif
#ifndef BrandingDir
  #define BrandingDir "..\branding\out"
#endif
#define AppExe "BSI-Remote.exe"
#define AppInternalName "BSI-Remote"

[Setup]
AppId={{8C1B6A52-6C0F-4D8E-9B7A-2E5B1C3F9A10}
AppName=BSI Remote
AppVersion={#AppVersion}
AppVerName=BSI Remote {#AppVersion}
AppPublisher=BSI Tecnologia
AppPublisherURL=https://bsitecnologia.com.br
AppSupportURL=https://suporte.bsitecnologia.com.br
AppCopyright=BSI Tecnologia — baseado no RustDesk (AGPL-3.0)
VersionInfoCompany=BSI Tecnologia
VersionInfoDescription=Instalador do BSI Remote
VersionInfoVersion={#AppVersion}
OutputDir={#OutputDir}
OutputBaseFilename=BSI-Remote-Setup
SetupIconFile={#BrandingDir}\app_icon.ico
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
CreateAppDir=no
Uninstallable=no
DisableProgramGroupPage=yes
DisableWelcomePage=no
ShowLanguageDialog=no
InfoBeforeFile=info-antes.txt
CloseApplications=force

[Languages]
Name: "ptbr"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Messages]
ptbr.WelcomeLabel2=Este assistente vai instalar o [name/ver] — suporte remoto da BSI Tecnologia.%n%nCom ele, nossa equipe técnica pode acessar este computador com a sua autorização.

[Tasks]
Name: "desktopicon"; Description: "Criar atalho na área de trabalho"
Name: "autostart"; Description: "Mostrar o BSI Remote na bandeja ao iniciar o Windows"
Name: "unattended"; Description: "Permitir acesso não supervisionado (sem alguém presente para aceitar) — exige definir uma senha permanente"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{tmp}\bsi-remote"; Flags: ignoreversion recursesubdirs createallsubdirs

[Code]
var
  PwdPage: TInputQueryWizardPage;

function InstalledExe: String;
begin
  Result := ExpandConstant('{commonpf64}\{#AppInternalName}\{#AppExe}');
end;

procedure InitializeWizard;
begin
  PwdPage := CreateInputQueryPage(wpSelectTasks,
    'Acesso não supervisionado',
    'Defina a senha permanente deste computador',
    'Com esta senha, a equipe da BSI Tecnologia poderá acessar este computador mesmo ' +
    'sem ninguém presente para aceitar a conexão. Use uma senha forte, guarde-a em ' +
    'local seguro e informe-a somente ao técnico autorizado. Você pode desativar o ' +
    'acesso a qualquer momento desinstalando o BSI Remote.');
  PwdPage.Add('Senha (mínimo 8 caracteres, com letras e números):', True);
  PwdPage.Add('Confirme a senha:', True);
end;

function ShouldSkipPage(PageID: Integer): Boolean;
begin
  Result := (PageID = PwdPage.ID) and not WizardIsTaskSelected('unattended');
end;

function HasLetterAndDigit(const S: String): Boolean;
var
  I: Integer;
  L, D: Boolean;
begin
  L := False; D := False;
  for I := 1 to Length(S) do begin
    if (S[I] >= '0') and (S[I] <= '9') then D := True
    else if ((S[I] >= 'a') and (S[I] <= 'z')) or ((S[I] >= 'A') and (S[I] <= 'Z')) then L := True;
  end;
  Result := L and D;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  P: String;
begin
  Result := True;
  if CurPageID = PwdPage.ID then begin
    P := PwdPage.Values[0];
    if Length(P) < 8 then begin
      MsgBox('A senha deve ter pelo menos 8 caracteres.', mbError, MB_OK); Result := False;
    end else if not HasLetterAndDigit(P) then begin
      MsgBox('Use letras e números na senha.', mbError, MB_OK); Result := False;
    end else if (Pos('"', P) > 0) or (Pos(' ', P) > 0) then begin
      MsgBox('A senha não pode conter espaços nem aspas.', mbError, MB_OK); Result := False;
    end else if P <> PwdPage.Values[1] then begin
      MsgBox('As senhas não conferem.', mbError, MB_OK); Result := False;
    end;
  end;
end;

{ Executa o aplicativo instalado e devolve a saída (sem registrar no log). }
function RunApp(const Params: String; var Output: String): Boolean;
var
  R: TExecOutput;
  Code, I: Integer;
begin
  Output := '';
  Result := ExecAndCaptureOutput(InstalledExe, Params, '', SW_HIDE, ewWaitUntilTerminated, Code, R);
  if Result then
    for I := 0 to GetArrayLength(R.StdOut) - 1 do
      Output := Output + R.StdOut[I];
end;

procedure SetPermanentPassword(const Pwd: String);
var
  I: Integer;
  Captured: String;
begin
  { O serviço precisa estar no ar para receber a senha via IPC. }
  for I := 1 to 15 do begin
    if RunApp('--password "' + Pwd + '"', Captured) and (Pos('Done', Captured) > 0) then Exit;
    Sleep(2000);
  end;
  MsgBox('O BSI Remote foi instalado, mas não foi possível definir a senha permanente agora.' + #13#10 +
         'Peça ao técnico da BSI Tecnologia para configurá-la no próximo atendimento.', mbInformation, MB_OK);
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Code, I: Integer;
  Src: String;
begin
  if CurStep <> ssPostInstall then Exit;

  WizardForm.StatusLabel.Caption := 'Instalando o BSI Remote e o serviço do Windows...';
  Src := ExpandConstant('{tmp}\bsi-remote\{#AppExe}');
  if not Exec(Src, '--silent-install', '', SW_HIDE, ewWaitUntilTerminated, Code) then
    RaiseException('Falha ao executar a instalação (' + SysErrorMessage(Code) + ').');

  for I := 1 to 120 do begin
    if FileExists(InstalledExe) then Break;
    Sleep(1000);
  end;
  if not FileExists(InstalledExe) then
    RaiseException('A instalação não foi concluída. Tente novamente ou use a versão portátil.');

  if not WizardIsTaskSelected('desktopicon') then begin
    DeleteFile(ExpandConstant('{commondesktop}\{#AppInternalName}.lnk'));
    DeleteFile(ExpandConstant('{userdesktop}\{#AppInternalName}.lnk'));
  end;
  if not WizardIsTaskSelected('autostart') then
    DeleteFile(ExpandConstant('{commonstartup}\{#AppInternalName} Tray.lnk'));

  if WizardIsTaskSelected('unattended') then begin
    WizardForm.StatusLabel.Caption := 'Configurando o acesso não supervisionado...';
    SetPermanentPassword(PwdPage.Values[0]);
  end;
end;

[Run]
Filename: "{commonpf64}\{#AppInternalName}\{#AppExe}"; Description: "Abrir o BSI Remote agora"; Flags: postinstall nowait skipifsilent runasoriginaluser
