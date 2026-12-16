; ==========================================================================
;  Inštalátor PZS (eZdravie) – sprievodca v štýle Inno Setup
;  Krok 1: SafeNet Minidriver x64 (tichá inštalácia MSI)
;  Krok 2: Certifikáty NCZI
;          - Root CA            -> Dôveryhodné koreňové CA – Podnik (certutil -enterprise Root)
;          - koncový certifikát -> Aktuálny používateľ \ Iní ľudia (AddressBook)
;          - ostatné (CA)       -> Aktuálny používateľ \ Sprostredkujúce CA (CA)
;  Krok 3: Úprava opakovaného vyžiadania PIN
;          - HKLM\Software\(Wow6432Node\)Microsoft\Cryptography\Calais
;            CardDisconnectPowerDownDelay = 28800 (DWORD, 8 h), potom reštart služby SCardSvr
;            (kľúč nie je dokumentovaný Microsoftom)
;
;  Súbor patrí do priečinka "install PZS\install PZS" (vedľa Certifikaty\ a SafeNet-...).
;  Pre Inno Setup 7.x (pri 6.x zmaž riadok SetupArchitecture a odkomentuj Architectures*).
; ==========================================================================

#define AppName      "Inštalácia PZS – SafeNet a certifikáty"
#define AppVersion   "1.0"
; dátum zostavenia – doplní sa automaticky pri kompilácii
#define BuildDate    GetDateTimeString('dd/mm/yyyy', '.', ':')
#define BuildStamp   GetDateTimeString('yyyy/mm/dd', '-', ':')
#define BuildVer     GetDateTimeString('yyyy/mm/dd', '.', ':')
#define SafeNetDir   "SafeNet-Minidriver R6 Post GA\MSI\X64"
#define SafeNetMsi   "SafeNet-Minidriver-x64-10.8-R6.msi"
#define RootCert     "NCZI_RootCA-1.crt"
#define LeafCert     "services.infra.npz.sk.der"

[Setup]
AppId={{6B0F3E52-8C1D-4F7A-9E2B-5D4C3A1B0F21}
AppName={#AppName}
AppVersion={#AppVersion} ({#BuildDate})
AppVerName={#AppName} – zostavené {#BuildDate}
VersionInfoVersion={#BuildVer}.0
VersionInfoProductVersion={#BuildVer}.0
VersionInfoDescription=Inštalátor PZS eZdravie, zostavené {#BuildDate}
AppPublisher=VIAIMAGIA.COM
AppPublisherURL=https://viaimagia.com
VersionInfoCompany=VIAIMAGIA.COM
AppCopyright=© VIAIMAGIA.COM
SetupArchitecture=x64
; Inno Setup 6.x:
;ArchitecturesAllowed=x64compatible
;ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
CreateAppDir=no
Uninstallable=no
DisableProgramGroupPage=yes
DisableWelcomePage=no
ShowLanguageDialog=no
WizardStyle=modern
SetupIconFile=Grafika\PZS-Instalator.ico
WizardImageFile=Grafika\WizardImage-100.bmp,Grafika\WizardImage-125.bmp,Grafika\WizardImage-150.bmp,Grafika\WizardImage-175.bmp,Grafika\WizardImage-200.bmp
WizardSmallImageFile=Grafika\WizardSmall-100.bmp,Grafika\WizardSmall-125.bmp,Grafika\WizardSmall-150.bmp,Grafika\WizardSmall-175.bmp,Grafika\WizardSmall-200.bmp
WizardImageStretch=no
WizardImageBackColor=$FBF7F3
SetupLogging=yes
RestartIfNeededByRun=no
AlwaysRestart=no
OutputDir=Output
OutputBaseFilename=PZS-Instalator-{#BuildStamp}
Compression=lzma2
SolidCompression=yes

[Languages]
#ifexist AddBackslash(CompilerPath) + "Languages\Slovak.isl"
Name: "sk"; MessagesFile: "compiler:Languages\Slovak.isl"
#else
; Slovak.isl nie je v inštalácii Inno Setup – použije sa čeština.
; (Slovenčinu stiahneš z jrsoftware.org/files/istrans a dáš do Languages\)
Name: "cs"; MessagesFile: "compiler:Languages\Czech.isl"
#endif

[Messages]
BeveledLabel=VIAIMAGIA.COM  ·  zostavené {#BuildDate}
WelcomeLabel1=Inštalácia PZS pre eZdravie
WelcomeLabel2=Sprievodca vykoná tieto kroky:%n%n  1. SafeNet Minidriver x64 (ovládač čipovej karty / tokenu)%n  2. Certifikáty NCZI%n  3. Úprava opakovaného vyžiadania PIN%n%nVerzia balíka: zostavené {#BuildDate}%n%nPred pokračovaním vyberte čipovú kartu z čítačky a zatvorte prehliadače.
SelectTasksDesc=Ktoré kroky sa majú vykonať?
SelectTasksLabel2=Vyberte kroky inštalácie a kliknite na Ďalej.

[Tasks]
Name: "safenet"; Description: "Krok 1: SafeNet Minidriver x64 10.8 R6"; GroupDescription: "Kroky inštalácie:"
Name: "certs";   Description: "Krok 2: Certifikáty NCZI (používateľ + Root CA do podnikových)"; GroupDescription: "Kroky inštalácie:"
Name: "pin";     Description: "Krok 3: Úprava opakovaného vyžiadania PIN (karta ostane aktívna 8 h)"; GroupDescription: "Kroky inštalácie:"

[Files]
Source: "{#SafeNetDir}\{#SafeNetMsi}"; DestDir: "{tmp}"; Flags: deleteafterinstall; Tasks: safenet
; certifikáty do ProgramData, aby ich prečítal aj prihlásený (neadmin) používateľ
Source: "Certifikaty\*"; DestDir: "{commonappdata}\PZS-Instalator\Certifikaty"; Flags: ignoreversion; Tasks: certs

[Registry]
; Krok 3 – podľa dokumentu "Úprava registry kľúča": 64-bit aj 32-bit (Wow6432Node) vetva
Root: HKLM64; Subkey: "Software\Microsoft\Cryptography\Calais"; ValueType: dword; ValueName: "CardDisconnectPowerDownDelay"; ValueData: "28800"; Tasks: pin
Root: HKLM32; Subkey: "Software\Microsoft\Cryptography\Calais"; ValueType: dword; ValueName: "CardDisconnectPowerDownDelay"; ValueData: "28800"; Tasks: pin

[Code]
var
  NeedsRestart: Boolean;
  Errors: String;

procedure SetStatus(const S: String);
begin
  WizardForm.StatusLabel.Caption := S;
  WizardForm.FilenameLabel.Caption := '';
  Log(S);
end;

procedure AddError(const S: String);
begin
  Errors := Errors + '• ' + S + #13#10;
  Log('CHYBA: ' + S);
end;

{ ---------------- Krok 1: SafeNet ---------------- }
procedure InstallSafeNet;
var
  rc: Integer;
  Params: String;
begin
  SetStatus('Krok 1/3: Inštalujem SafeNet Minidriver x64…');
  Params := '/i "' + ExpandConstant('{tmp}\{#SafeNetMsi}') + '" /qn /norestart /l*v "' +
            ExpandConstant('{%TEMP}\safenet-install.log') + '"';
  if not Exec(ExpandConstant('{sys}\msiexec.exe'), Params, '', SW_HIDE, ewWaitUntilTerminated, rc) then
    AddError('SafeNet: msiexec sa nepodarilo spustiť (' + SysErrorMessage(rc) + ')')
  else
    case rc of
      0:    Log('SafeNet nainštalovaný');
      3010: NeedsRestart := True;
      1638: Log('SafeNet už je nainštalovaný (iná verzia)');
    else
      AddError('SafeNet: msiexec skončil s kódom ' + IntToStr(rc) + ' (log: %TEMP%\safenet-install.log)');
    end;
end;

{ ---------------- Krok 2: Certifikáty ---------------- }
procedure ImportCert(const FileName: String);
var
  rc: Integer;
  Name, Store, Certutil: String;
  Ok: Boolean;
begin
  Name := ExtractFileName(FileName);
  Certutil := ExpandConstant('{sys}\certutil.exe');
  if CompareText(Name, '{#RootCert}') = 0 then
  begin
    SetStatus('Krok 2/3: ' + Name + ' → Dôveryhodné koreňové CA (podnik)');
    Ok := Exec(Certutil, '-enterprise -f -addstore Root "' + FileName + '"', '', SW_HIDE, ewWaitUntilTerminated, rc);
  end
  else
  begin
    if CompareText(Name, '{#LeafCert}') = 0 then Store := 'AddressBook' else Store := 'CA';
    SetStatus('Krok 2/3: ' + Name + ' → používateľ \ ' + Store);
    { spustené ako prihlásený používateľ, nie ako admin }
    Ok := ExecAsOriginalUser(Certutil, '-user -f -addstore ' + Store + ' "' + FileName + '"', '', SW_HIDE, ewWaitUntilTerminated, rc);
  end;
  if not Ok then
    AddError(Name + ': certutil sa nepodarilo spustiť')
  else if rc <> 0 then
    AddError(Name + ': certutil kód ' + IntToStr(rc));
end;

procedure ImportCerts;
var
  Dir: String;
  FR: TFindRec;
begin
  Dir := ExpandConstant('{commonappdata}\PZS-Instalator\Certifikaty');
  if FindFirst(Dir + '\*', FR) then
  try
    repeat
      if (FR.Attributes and FILE_ATTRIBUTE_DIRECTORY) = 0 then
        ImportCert(Dir + '\' + FR.Name);
    until not FindNext(FR);
  finally
    FindClose(FR);
  end
  else
    AddError('Nenašiel som certifikáty v ' + Dir);
  DelTree(ExpandConstant('{commonappdata}\PZS-Instalator'), True, True, True);
end;

{ ---------------- Krok 3: PIN – reštart služby Smart Card ---------------- }
procedure RestartSmartCardService;
var
  rc: Integer;
begin
  SetStatus('Krok 3/3: Reštartujem službu Smart Card (SCardSvr)…');
  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -Command "Restart-Service SCardSvr -Force"', '', SW_HIDE, ewWaitUntilTerminated, rc) or (rc <> 0) then
    AddError('Službu SCardSvr sa nepodarilo reštartovať (kód ' + IntToStr(rc) + '). Pomôže reštart PC.');
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    WizardForm.ProgressGauge.Style := npbstMarquee;
    if WizardIsTaskSelected('safenet') then InstallSafeNet;
    if WizardIsTaskSelected('certs') then ImportCerts;
    if WizardIsTaskSelected('pin') then RestartSmartCardService;
    WizardForm.ProgressGauge.Style := npbstNormal;
    if Errors <> '' then
      SuppressibleMsgBox('Inštalácia skončila s chybami:' + #13#10#13#10 + Errors, mbError, MB_OK, IDOK);
  end;
end;

{ Reštart PC sa nikdy neponúka ani nevykonáva – iba sa odporučí na poslednej stránke }
procedure CurPageChanged(CurPageID: Integer);
begin
  if (CurPageID = wpFinished) and NeedsRestart then
    WizardForm.FinishedLabel.Caption := WizardForm.FinishedLabel.Caption + #13#10#13#10 +
      'SafeNet odporúča reštart počítača. Nemusíte ho robiť hneď – reštartujte PC neskôr, keď sa vám to hodí.';
end;
